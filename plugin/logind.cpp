#include "logind.h"

#include <QDBusConnection>
#include <QDBusError>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusVariant>
#include <QLoggingCategory>

Q_LOGGING_CATEGORY(logLogind, "myelin.logind", QtInfoMsg)

namespace {

const QString login1 = QStringLiteral("org.freedesktop.login1");
const QString managerPath = QStringLiteral("/org/freedesktop/login1");
const QString managerInterface = QStringLiteral("org.freedesktop.login1.Manager");
const QString sessionInterface = QStringLiteral("org.freedesktop.login1.Session");
const QString propertiesInterface = QStringLiteral("org.freedesktop.DBus.Properties");

QDBusConnection bus() { return QDBusConnection::systemBus(); }

} // namespace

Logind::Logind(QObject* parent): QObject(parent) {
	if (!bus().isConnected()) {
		this->warnOnce("bus", "no system bus: " + bus().lastError().message());
		return;
	}
	// The manager's signal needs no session
	bus().connect(login1, managerPath, managerInterface, "PrepareForSleep", this, SLOT(handleSleep(bool)));
	this->resolve(QStringLiteral("auto"), true);
}

bool Logind::available() const { return this->mAvailable; }
QString Logind::sessionPath() const { return this->mPath; }
bool Logind::lockedHint() const { return this->mLockedHint; }
bool Logind::sleepDelayHeld() const { return this->mDelay.isValid(); }

// GetSession("auto"): the caller's session, else (a user service has none)
// the user's display session. $XDG_SESSION_ID when that fails.
void Logind::resolve(const QString& name, bool fallback) {
	auto call = bus().asyncCall(
	    QDBusMessage::createMethodCall(login1, managerPath, managerInterface, "GetSession") << name
	);
	auto* watcher = new QDBusPendingCallWatcher(call, this);
	QObject::connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, name, fallback](QDBusPendingCallWatcher* w) {
		w->deleteLater();
		const QDBusPendingReply<QDBusObjectPath> reply = *w;
		if (reply.isError()) {
			const auto id = qEnvironmentVariable("XDG_SESSION_ID");
			if (fallback && !id.isEmpty()) {
				this->resolve(id, false);
				return;
			}
			this->warnOnce(
			    "session",
			    QStringLiteral("no logind session for \"%1\": %2 (lock and unlock requests and LockedHint are not followed)")
			        .arg(name, reply.error().message())
			);
			return;
		}
		this->mPath = reply.value().path();
		this->subscribe();
		this->readLockedHint();
	});
}

// Subscribed before LockedHint is read, so no change falls in between
void Logind::subscribe() {
	bus().connect(login1, this->mPath, sessionInterface, "Lock", this, SLOT(handleLock()));
	bus().connect(login1, this->mPath, sessionInterface, "Unlock", this, SLOT(handleUnlock()));
	bus().connect(
	    login1,
	    this->mPath,
	    propertiesInterface,
	    "PropertiesChanged",
	    this,
	    SLOT(handlePropertiesChanged(QString, QVariantMap, QStringList))
	);
}

void Logind::readLockedHint() {
	auto call = bus().asyncCall(
	    QDBusMessage::createMethodCall(login1, this->mPath, propertiesInterface, "Get")
	    << sessionInterface << QStringLiteral("LockedHint")
	);
	auto* watcher = new QDBusPendingCallWatcher(call, this);
	QObject::connect(watcher, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher* w) {
		w->deleteLater();
		const QDBusPendingReply<QDBusVariant> reply = *w;
		if (reply.isError()) {
			this->warnOnce("hint", "could not read LockedHint: " + reply.error().message());
		} else {
			this->setHint(reply.value().variant().toBool());
		}
		// The hint first, then the flag: a handler of availableChanged reads it
		if (!this->mAvailable) {
			this->mAvailable = true;
			emit this->availableChanged();
		}
	});
}

void Logind::setHint(bool locked) {
	if (locked == this->mLockedHint) return;
	this->mLockedHint = locked;
	emit this->lockedHintChanged();
}

void Logind::setLockedHint(bool locked) {
	if (this->mPath.isEmpty()) return;
	auto call = bus().asyncCall(
	    QDBusMessage::createMethodCall(login1, this->mPath, sessionInterface, "SetLockedHint") << locked
	);
	auto* watcher = new QDBusPendingCallWatcher(call, this);
	QObject::connect(watcher, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher* w) {
		w->deleteLater();
		const QDBusPendingReply<> reply = *w;
		if (reply.isError()) this->warnOnce("sethint", "could not set LockedHint: " + reply.error().message());
	});
}

void Logind::takeSleepDelay() {
	this->mDelayWanted = true;
	if (this->mDelay.isValid() || this->mDelayPending || !bus().isConnected()) return;
	if (!QDBusUnixFileDescriptor::isSupported()) {
		this->warnOnce("fd", "this Qt cannot pass file descriptors over D-Bus: no sleep delay");
		return;
	}
	this->mDelayPending = true;
	auto call = bus().asyncCall(
	    QDBusMessage::createMethodCall(login1, managerPath, managerInterface, "Inhibit")
	    << QStringLiteral("sleep") << QStringLiteral("myelin") << QStringLiteral("Lock the screen before sleep")
	    << QStringLiteral("delay")
	);
	auto* watcher = new QDBusPendingCallWatcher(call, this);
	QObject::connect(watcher, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher* w) {
		this->mDelayPending = false;
		{
			const QDBusPendingReply<QDBusUnixFileDescriptor> reply = *w;
			if (reply.isError()) {
				// Refused while another delay is pending for this sleep: taken again
				// after the wake-up (PrepareForSleep false)
				this->warnOnce("inhibit", "could not take a sleep delay: " + reply.error().message());
			} else if (this->mDelayWanted) {
				this->mDelay = reply.value();
				emit this->sleepDelayHeldChanged();
			}
			// Not wanted any more: the reply's copy closes with it
		}
		// The watcher holds the reply message, which holds a copy of the
		// descriptor: it has to go too, or the delay outlives a release
		w->deleteLater();
	});
}

void Logind::releaseSleepDelay() {
	this->mDelayWanted = false;
	if (!this->mDelay.isValid()) return;
	this->mDelay = QDBusUnixFileDescriptor();
	emit this->sleepDelayHeldChanged();
}

void Logind::handleLock() { emit this->lockRequested(); }
void Logind::handleUnlock() { emit this->unlockRequested(); }
void Logind::handleSleep(bool start) { emit this->prepareForSleep(start); }

void Logind::handlePropertiesChanged(const QString& interface, const QVariantMap& changed, const QStringList& invalidated) {
	if (interface != sessionInterface) return;
	if (changed.contains("LockedHint")) this->setHint(changed.value("LockedHint").toBool());
	else if (invalidated.contains("LockedHint")) this->readLockedHint();
}

// The same failure would repeat on every call
void Logind::warnOnce(const QString& key, const QString& message) {
	if (this->mWarned.contains(key)) return;
	this->mWarned.append(key);
	qCWarning(logLogind).noquote() << message;
}
