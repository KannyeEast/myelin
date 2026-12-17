#include "keyboard.h"

#include <QCoreApplication>
#include <QGuiApplication>
#include <QtGui/qguiapplication_platform.h>
#include <QtGui/qtguiglobal.h>

#if QT_CONFIG(wayland) && QT_CONFIG(xkbcommon)
#include <cstring>
#include <sys/mman.h>
#include <unistd.h>
#include <wayland-client.h>
#include <xkbcommon/xkbcommon.h>
#endif

namespace {

#if QT_CONFIG(wayland) && QT_CONFIG(xkbcommon)

xkb_context* context = nullptr;

// The keymap: only the Caps Lock modifier's index is kept. The descriptor is
// always closed; a keymap that can't be read or parsed leaves no index.
void onKeymap(void* data, wl_keyboard* /*keyboard*/, uint32_t format, int32_t fd, uint32_t size) {
	auto* seat = static_cast<KeyboardSeat*>(data);
	quint32 index = XKB_MOD_INVALID;
	if (format == WL_KEYBOARD_KEYMAP_FORMAT_XKB_V1 && size > 0 && context != nullptr) {
		// MAP_PRIVATE: version 7 and later only allow that
		void* map = mmap(nullptr, size, PROT_READ, MAP_PRIVATE, fd, 0);
		if (map != MAP_FAILED) {
			const char* text = static_cast<const char*>(map);
			xkb_keymap* keymap = xkb_keymap_new_from_buffer(
			    context,
			    text,
			    strnlen(text, size),
			    XKB_KEYMAP_FORMAT_TEXT_V1,
			    XKB_KEYMAP_COMPILE_NO_FLAGS
			);
			munmap(map, size);
			if (keymap != nullptr) {
				index = xkb_keymap_mod_get_index(keymap, XKB_MOD_NAME_CAPS);
				xkb_keymap_unref(keymap);
			}
		}
	}
	if (fd >= 0) close(fd);
	seat->setCapsIndex(index);
}

void onEnter(void*, wl_keyboard*, uint32_t, wl_surface*, wl_array*) {}
void onLeave(void*, wl_keyboard*, uint32_t, wl_surface*) {}
// Keys are never read
void onKey(void*, wl_keyboard*, uint32_t, uint32_t, uint32_t, uint32_t) {}

void onModifiers(
    void* data,
    wl_keyboard* /*keyboard*/,
    uint32_t /*serial*/,
    uint32_t /*depressed*/,
    uint32_t /*latched*/,
    uint32_t locked,
    uint32_t /*group*/
) {
	static_cast<KeyboardSeat*>(data)->setLocked(locked);
}

void onRepeatInfo(void*, wl_keyboard*, int32_t, int32_t) {}

// Every slot set: libwayland aborts on an event whose slot is null
const wl_keyboard_listener listener = {
    .keymap = onKeymap,
    .enter = onEnter,
    .leave = onLeave,
    .key = onKey,
    .modifiers = onModifiers,
    .repeat_info = onRepeatInfo,
};

#endif

} // namespace

KeyboardSeat* KeyboardSeat::instance() {
	static auto* seat = new KeyboardSeat();
	return seat;
}

KeyboardSeat::KeyboardSeat() {
#if QT_CONFIG(wayland) && QT_CONFIG(xkbcommon)
	auto* app = qGuiApp ? qGuiApp->nativeInterface<QNativeInterface::QWaylandApplication>() : nullptr;
	// No Wayland (offscreen), or a seat without a keyboard
	if (app == nullptr || app->seat() == nullptr || app->keyboard() == nullptr) return;
	context = app->xkbContext();
	if (context == nullptr) return;
	// Qt's default queue: the events come on the GUI thread
	this->mKeyboard = wl_seat_get_keyboard(app->seat());
	if (this->mKeyboard == nullptr) return;
	wl_keyboard_add_listener(this->mKeyboard, &listener, this);
	QObject::connect(qGuiApp, &QCoreApplication::aboutToQuit, this, &KeyboardSeat::release);
#endif
}

void KeyboardSeat::release() {
#if QT_CONFIG(wayland) && QT_CONFIG(xkbcommon)
	if (this->mKeyboard == nullptr) return;
	if (wl_proxy_get_version(reinterpret_cast<wl_proxy*>(this->mKeyboard)) >= WL_KEYBOARD_RELEASE_SINCE_VERSION) {
		wl_keyboard_release(this->mKeyboard);
	} else {
		wl_keyboard_destroy(this->mKeyboard);
	}
	this->mKeyboard = nullptr;
#endif
}

void KeyboardSeat::setCapsIndex(quint32 index) {
	this->mCapsIndex = index;
	const bool available = index < 32;
	if (available != this->mAvailable) {
		this->mAvailable = available;
		emit this->availableChanged();
	}
	// The new keymap's index may name another bit of the last locked mask
	this->setLocked(this->mLocked);
}

void KeyboardSeat::setLocked(quint32 locked) {
	this->mLocked = locked;
	const bool caps = this->mCapsIndex < 32 && (locked & (1u << this->mCapsIndex)) != 0;
	if (caps != this->mCapsLock) {
		this->mCapsLock = caps;
		emit this->capsLockChanged();
	}
}

Keyboard::Keyboard(QObject* parent): QObject(parent) {
	auto* seat = KeyboardSeat::instance();
	QObject::connect(seat, &KeyboardSeat::availableChanged, this, &Keyboard::availableChanged);
	QObject::connect(seat, &KeyboardSeat::capsLockChanged, this, &Keyboard::capsLockChanged);
}

bool Keyboard::available() const { return KeyboardSeat::instance()->available(); }
bool Keyboard::capsLock() const { return KeyboardSeat::instance()->capsLock(); }
