#include "pairingagent.h"

#include <QDBusAbstractAdaptor>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusError>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusServiceWatcher>
#include <QLoggingCategory>
#include <QRegularExpression>
#include <QSet>
#include <QTimer>

Q_LOGGING_CATEGORY(logAgent, "myelin.bluez", QtInfoMsg)

namespace {

const QString bluezService = QStringLiteral("org.bluez");
const QString agentPath = QStringLiteral("/org/myelin/agent");
const QString managerInterface = QStringLiteral("org.bluez.AgentManager1");
const QString errorRejected = QStringLiteral("org.bluez.Error.Rejected");
const QString errorCanceled = QStringLiteral("org.bluez.Error.Canceled");
const QString errorAlreadyExists = QStringLiteral("org.bluez.Error.AlreadyExists");

QDBusConnection bus() { return QDBusConnection::systemBus(); }

struct Request {
	QString kind;
	QString device;
	quint32 passkey = 0;
	quint32 entered = 0;
	QString pin;
	QString uuid;
	// The method call to answer later; empty for display requests
	QDBusMessage call;
};

} // namespace

// The one agent of the process. Never deleted: it outlives every handle and
// every reload generation.
class AgentCore: public QObject {
	Q_OBJECT

public:
	static AgentCore* instance() {
		static auto* core = new AgentCore();
		return core;
	}

	[[nodiscard]] bool registered() const { return this->mState == State::Registered; }
	[[nodiscard]] bool isDefault() const { return this->mDefault; }
	[[nodiscard]] const Request& request() const { return this->mRequest; }

	void setHandleActive(PairingAgent* handle, bool active) {
		if (active) {
			this->mHandles.insert(handle);
			this->sync();
		} else if (this->mHandles.remove(handle) && this->mHandles.isEmpty()) {
			// A reload may destroy the old handle before the new one turns active
			QTimer::singleShot(0, this, &AgentCore::sync);
		}
	}

	// Method calls BlueZ waits on: answered later, from the UI
	void hold(const QString& kind, const QDBusMessage& call, const QString& device, quint32 passkey = 0, const QString& uuid = {}) {
		call.setDelayedReply(true);
		this->replace({.kind = kind, .device = device, .passkey = passkey, .uuid = uuid, .call = call});
	}

	// Display requests: nothing to answer. DisplayPasskey repeats as keys are
	// typed on the device and updates the request in place.
	void show(const QString& kind, const QString& device, quint32 passkey, quint32 entered, const QString& pin) {
		if (this->mRequest.kind == kind && this->mRequest.device == device) {
			this->mRequest.passkey = passkey;
			this->mRequest.entered = entered;
			this->mRequest.pin = pin;
			emit this->requestChanged();
			return;
		}
		this->replace({.kind = kind, .device = device, .passkey = passkey, .entered = entered, .pin = pin});
	}

	void accept() {
		const auto& kind = this->mRequest.kind;
		if (kind != "confirm" && kind != "authorize" && kind != "service") return;
		bus().send(this->mRequest.call.createReply());
		this->end(true);
	}

	void reject() {
		if (this->mRequest.kind.isEmpty()) return;
		if (this->mRequest.call.type() == QDBusMessage::MethodCallMessage) {
			bus().send(this->mRequest.call.createErrorReply(errorRejected, "Rejected by the user"));
		} else {
			// Display requests: stop the pairing itself. Quickshell's cancelPair()
			// only works while its own Pair() call is pending, which times out
			// before BlueZ gives up.
			bus().asyncCall(QDBusMessage::createMethodCall(
			    bluezService,
			    this->mRequest.device,
			    "org.bluez.Device1",
			    "CancelPairing"
			));
		}
		this->end(false);
	}

	void submit(const QString& text) {
		if (this->mRequest.kind == "pin") {
			// BlueZ refuses PIN codes over 16 bytes (strlen, not characters)
			if (text.isEmpty() || text.toUtf8().size() > 16) return;
			bus().send(this->mRequest.call.createReply(text));
		} else if (this->mRequest.kind == "passkey") {
			static const QRegularExpression digits(QStringLiteral("^[0-9]{1,6}$"));
			if (!digits.match(text).hasMatch()) return;
			bus().send(this->mRequest.call.createReply(QVariant::fromValue(text.toUInt())));
		} else {
			return;
		}
		this->end(true);
	}

	void dismiss() {
		if (this->mRequest.kind.isEmpty()) return;
		const bool waiting = this->mRequest.call.type() == QDBusMessage::MethodCallMessage;
		if (waiting) bus().send(this->mRequest.call.createErrorReply(errorCanceled, "Canceled"));
		this->end(!waiting);
	}

	// BlueZ gave up on the request (timeout, the device went away): the call
	// is not answered any more
	void cancel() {
		if (this->mRequest.kind.isEmpty()) return;
		qCInfo(logAgent).noquote() << "BlueZ cancelled the" << this->mRequest.kind << "request";
		this->end(false);
	}

	// BlueZ dropped the agent (bluetoothd exits). It comes back through the
	// service watcher.
	void release() {
		qCInfo(logAgent) << "BlueZ released the pairing agent";
		this->lost();
	}

signals:
	void registeredChanged();
	void requestChanged();
	void finished(const QString& devicePath, bool ok);

private:
	enum class State : quint8 { Idle, Registering, Registered };

	AgentCore();

	[[nodiscard]] bool wanted() const { return !this->mHandles.isEmpty(); }

	// Brings the registration in line with whether any handle is active
	void sync() {
		if (this->wanted()) {
			if (this->mState == State::Idle && this->mExported) this->registerAgent();
			return;
		}
		// The previous default agent (if any) takes over again in BlueZ
		this->dismiss();
		if (this->mState == State::Registered) {
			bus().asyncCall(
			    QDBusMessage::createMethodCall(bluezService, "/org/bluez", managerInterface, "UnregisterAgent")
			    << QVariant::fromValue(QDBusObjectPath(agentPath))
			);
			this->setState(State::Idle, false);
		}
		// While Registering, the reply handler unregisters
	}

	void registerAgent() {
		this->mState = State::Registering;
		const auto generation = this->mGeneration;
		auto call = bus().asyncCall(
		    QDBusMessage::createMethodCall(bluezService, "/org/bluez", managerInterface, "RegisterAgent")
		    << QVariant::fromValue(QDBusObjectPath(agentPath)) << QStringLiteral("KeyboardDisplay")
		);
		auto* watcher = new QDBusPendingCallWatcher(call, this);
		QObject::connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, generation](QDBusPendingCallWatcher* w) {
			w->deleteLater();
			// bluetoothd went away meanwhile; its return registers again
			if (generation != this->mGeneration) return;
			const QDBusPendingReply<> reply = *w;
			// AlreadyExists: BlueZ still has this connection's agent, e.g. after
			// an unregister that did not get through
			if (reply.isError() && reply.error().name() != errorAlreadyExists) {
				this->mState = State::Idle;
				this->warnOnce("could not register the pairing agent: " + reply.error().message());
				return;
			}
			this->setState(State::Registered, false);
			this->mWarned = false;
			// Turned off while the call was out
			if (!this->wanted()) {
				this->sync();
				return;
			}
			this->requestDefault();
		});
	}

	void requestDefault() {
		const auto generation = this->mGeneration;
		auto call = bus().asyncCall(
		    QDBusMessage::createMethodCall(bluezService, "/org/bluez", managerInterface, "RequestDefaultAgent")
		    << QVariant::fromValue(QDBusObjectPath(agentPath))
		);
		auto* watcher = new QDBusPendingCallWatcher(call, this);
		QObject::connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, generation](QDBusPendingCallWatcher* w) {
			w->deleteLater();
			if (generation != this->mGeneration || this->mState != State::Registered) return;
			const QDBusPendingReply<> reply = *w;
			if (reply.isError()) {
				this->warnOnce("could not become the default pairing agent: " + reply.error().message());
				return;
			}
			qCInfo(logAgent) << "Registered as the default pairing agent";
			this->setState(State::Registered, true);
		});
	}

	// bluetoothd is gone: its agents and requests with it
	void lost() {
		this->mGeneration++;
		this->cancel();
		this->setState(State::Idle, false);
	}

	void setState(State state, bool isDefault) {
		const bool changed = (state == State::Registered) != this->registered() || isDefault != this->mDefault;
		this->mState = state;
		this->mDefault = isDefault;
		if (changed) emit this->registeredChanged();
	}

	// A new request replaces the open one, which is answered Canceled.
	// BlueZ sends one request per agent at a time, so this is rare.
	void replace(Request request) {
		if (!this->mRequest.kind.isEmpty()) this->dismiss();
		// Which requests BlueZ sends is the first question when a pairing fails;
		// the code itself stays out of the log
		qCInfo(logAgent).noquote() << "Request" << request.kind << "for" << request.device;
		this->mRequest = std::move(request);
		emit this->requestChanged();
	}

	void end(bool ok) {
		const auto device = this->mRequest.device;
		this->mRequest = {};
		emit this->requestChanged();
		emit this->finished(device, ok);
	}

	// Without bluetoothd every retry would fail the same way
	void warnOnce(const QString& message) {
		if (this->mWarned) return;
		this->mWarned = true;
		qCWarning(logAgent).noquote() << message;
	}

	QSet<PairingAgent*> mHandles;
	State mState = State::Idle;
	bool mDefault = false;
	bool mExported = false;
	bool mWarned = false;
	// Bumped when bluetoothd goes away, so replies from before are ignored
	quint64 mGeneration = 0;
	Request mRequest;
};

// org.bluez.Agent1 on the agent object. Calls that need an answer keep their
// message (the QDBusMessage argument) and are answered later; their return
// value here is not sent.
class Agent1Adaptor: public QDBusAbstractAdaptor {
	Q_OBJECT
	Q_CLASSINFO("D-Bus Interface", "org.bluez.Agent1")

public:
	explicit Agent1Adaptor(AgentCore* core): QDBusAbstractAdaptor(core), core(core) {}

public slots:
	void Release() { this->core->release(); }

	QString RequestPinCode(const QDBusObjectPath& device, const QDBusMessage& message) {
		this->core->hold("pin", message, device.path());
		return {};
	}

	void DisplayPinCode(const QDBusObjectPath& device, const QString& pincode) {
		this->core->show("displayPin", device.path(), 0, 0, pincode);
	}

	quint32 RequestPasskey(const QDBusObjectPath& device, const QDBusMessage& message) {
		this->core->hold("passkey", message, device.path());
		return 0;
	}

	void DisplayPasskey(const QDBusObjectPath& device, quint32 passkey, quint16 entered) {
		this->core->show("displayPasskey", device.path(), passkey, entered, {});
	}

	void RequestConfirmation(const QDBusObjectPath& device, quint32 passkey, const QDBusMessage& message) {
		this->core->hold("confirm", message, device.path(), passkey);
	}

	void RequestAuthorization(const QDBusObjectPath& device, const QDBusMessage& message) {
		this->core->hold("authorize", message, device.path());
	}

	void AuthorizeService(const QDBusObjectPath& device, const QString& uuid, const QDBusMessage& message) {
		this->core->hold("service", message, device.path(), 0, uuid);
	}

	void Cancel() { this->core->cancel(); }

private:
	AgentCore* core;
};

AgentCore::AgentCore() {
	new Agent1Adaptor(this);
	if (!bus().isConnected()) {
		this->warnOnce("no system bus: " + bus().lastError().message());
		return;
	}
	this->mExported = bus().registerObject(agentPath, this, QDBusConnection::ExportAdaptors);
	if (!this->mExported) {
		this->warnOnce("could not export the pairing agent at " + agentPath);
		return;
	}

	auto* watcher = new QDBusServiceWatcher(
	    bluezService,
	    bus(),
	    QDBusServiceWatcher::WatchForRegistration | QDBusServiceWatcher::WatchForUnregistration,
	    this
	);
	QObject::connect(watcher, &QDBusServiceWatcher::serviceUnregistered, this, [this] {
		qCInfo(logAgent) << "bluetoothd left the bus";
		this->lost();
	});
	QObject::connect(watcher, &QDBusServiceWatcher::serviceRegistered, this, [this] {
		qCInfo(logAgent) << "bluetoothd is on the bus";
		this->sync();
	});
}

PairingAgent::PairingAgent(QObject* parent): QObject(parent) {
	auto* core = AgentCore::instance();
	QObject::connect(core, &AgentCore::registeredChanged, this, &PairingAgent::registeredChanged);
	QObject::connect(core, &AgentCore::requestChanged, this, &PairingAgent::requestChanged);
	QObject::connect(core, &AgentCore::finished, this, &PairingAgent::finished);
}

PairingAgent::~PairingAgent() { AgentCore::instance()->setHandleActive(this, false); }

bool PairingAgent::active() const { return this->mActive; }

void PairingAgent::setActive(bool active) {
	if (active == this->mActive) return;
	this->mActive = active;
	AgentCore::instance()->setHandleActive(this, active);
	emit this->activeChanged();
}

bool PairingAgent::registered() const { return AgentCore::instance()->registered(); }
bool PairingAgent::isDefault() const { return AgentCore::instance()->isDefault(); }
QString PairingAgent::kind() const { return AgentCore::instance()->request().kind; }
QString PairingAgent::devicePath() const { return AgentCore::instance()->request().device; }
quint32 PairingAgent::passkey() const { return AgentCore::instance()->request().passkey; }
quint32 PairingAgent::entered() const { return AgentCore::instance()->request().entered; }
QString PairingAgent::pin() const { return AgentCore::instance()->request().pin; }
QString PairingAgent::uuid() const { return AgentCore::instance()->request().uuid; }

void PairingAgent::accept() { AgentCore::instance()->accept(); }
void PairingAgent::reject() { AgentCore::instance()->reject(); }
void PairingAgent::submit(const QString& text) { AgentCore::instance()->submit(text); }
void PairingAgent::dismiss() { AgentCore::instance()->dismiss(); }

#include "pairingagent.moc"
