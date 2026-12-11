#pragma once

#include <QDBusUnixFileDescriptor>
#include <QObject>
#include <QString>
#include <QStringList>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

// The shell's own logind session (org.freedesktop.login1) as seen from the
// lock screen: logind's requests to lock and unlock it, the sleep that is
// about to start, the session's LockedHint, and a sleep delay lock.
//
// The session is the one logind calls "auto" for this process (from a user
// service: the user's display session), else $XDG_SESSION_ID. Lock and Unlock
// are sent to the session's real object path; a match on .../session/auto
// never fires, so the path is resolved first.
//
// Each Logind object talks to logind on its own: a hot reload builds a new one
// (and takes a new sleep delay) before the old one goes away with its delay.
class Logind : public QObject {
	Q_OBJECT
	QML_ELEMENT

	// The session was found and its LockedHint read (lockedHint is valid)
	Q_PROPERTY(bool available READ available NOTIFY availableChanged)
	// The session's object path, "" until found
	Q_PROPERTY(QString sessionPath READ sessionPath NOTIFY availableChanged)
	// logind's LockedHint of the session: set by the locker (or the
	// compositor) while the screen is locked; it outlives a crashed locker
	Q_PROPERTY(bool lockedHint READ lockedHint NOTIFY lockedHintChanged)
	// A sleep delay lock is held (logind waits for its release, at most
	// InhibitDelayMaxSec, before the system sleeps)
	Q_PROPERTY(bool sleepDelayHeld READ sleepDelayHeld NOTIFY sleepDelayHeldChanged)

public:
	explicit Logind(QObject* parent = nullptr);

	[[nodiscard]] bool available() const;
	[[nodiscard]] QString sessionPath() const;
	[[nodiscard]] bool lockedHint() const;
	[[nodiscard]] bool sleepDelayHeld() const;

	// Session.SetLockedHint (allowed for the session's own user)
	Q_INVOKABLE void setLockedHint(bool locked);
	// Takes a sleep delay lock unless one is held or on its way
	Q_INVOKABLE void takeSleepDelay();
	// Closes the delay lock (every copy of its file descriptor), so the
	// sleep goes ahead; a lock still on its way is closed when it arrives
	Q_INVOKABLE void releaseSleepDelay();

signals:
	void availableChanged();
	void lockedHintChanged();
	void sleepDelayHeldChanged();
	// logind asks the session's locker to lock (loginctl lock-session) or to
	// unlock (loginctl unlock-session)
	void lockRequested();
	void unlockRequested();
	// The system is about to sleep (start true) or woke up (start false)
	void prepareForSleep(bool start);

private slots:
	void handleLock();
	void handleUnlock();
	void handleSleep(bool start);
	void handlePropertiesChanged(const QString& interface, const QVariantMap& changed, const QStringList& invalidated);

private:
	void resolve(const QString& name, bool fallback);
	void subscribe();
	void readLockedHint();
	void setHint(bool locked);
	void warnOnce(const QString& key, const QString& message);

	QString mPath;
	bool mAvailable = false;
	bool mLockedHint = false;
	// The delay lock's file descriptor (a dup QtDBus keeps open until the
	// last copy goes); invalid while none is held
	QDBusUnixFileDescriptor mDelay;
	// An Inhibit call is out
	bool mDelayPending = false;
	// The caller wants the delay held (cleared by releaseSleepDelay, so a
	// reply that arrives after it is dropped)
	bool mDelayWanted = false;
	QStringList mWarned;
};
