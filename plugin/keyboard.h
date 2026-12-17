#pragma once

#include <QObject>
#include <QtQml/qqmlregistration.h>

struct wl_keyboard;

// The seat's Caps Lock as the compositor sees it, for the lock screen's
// "Caps Lock is on". One wl_keyboard of the process's own (from the seat Qt
// uses), shared by every Keyboard object and kept for the process's life, so a
// hot reload's new objects read the same state at once.
//
// Only its keymap (for the index of the Caps Lock modifier, "Lock") and its
// modifiers events are read: the key callback does nothing, no key or text is
// stored or logged. Caps Lock is on while that modifier is locked.
//
// A wl_keyboard gets modifiers only while one of the process's surfaces has
// the keyboard focus (niri sends enter and modifiers to every wl_keyboard of
// the focused client); until the first modifiers event capsLock is false.
// Without Wayland (offscreen), without a keyboard on the seat or without
// xkbcommon support in Qt, available and capsLock stay false and nothing is
// logged.
class KeyboardSeat: public QObject {
	Q_OBJECT

public:
	// The process's one instance, created on first use; never deleted (its
	// wl_keyboard is released when the application quits)
	static KeyboardSeat* instance();

	[[nodiscard]] bool available() const { return this->mAvailable; }
	[[nodiscard]] bool capsLock() const { return this->mCapsLock; }

	// From the wl_keyboard's listener
	void setCapsIndex(quint32 index);
	void setLocked(quint32 locked);

signals:
	void availableChanged();
	void capsLockChanged();

private:
	KeyboardSeat();
	void release();

	wl_keyboard* mKeyboard = nullptr;
	// The Caps Lock modifier's index in the current keymap; invalid: none
	quint32 mCapsIndex = 0xffffffff;
	quint32 mLocked = 0;
	bool mAvailable = false;
	bool mCapsLock = false;
};

class Keyboard: public QObject {
	Q_OBJECT
	QML_ELEMENT

	// A keymap with a Caps Lock modifier came: capsLock means something
	Q_PROPERTY(bool available READ available NOTIFY availableChanged)
	// The Caps Lock modifier is locked (Caps Lock is on)
	Q_PROPERTY(bool capsLock READ capsLock NOTIFY capsLockChanged)

public:
	explicit Keyboard(QObject* parent = nullptr);

	[[nodiscard]] bool available() const;
	[[nodiscard]] bool capsLock() const;

signals:
	void availableChanged();
	void capsLockChanged();
};
