/* Force-included on kernels older than 4.2, which lack these helpers. */
#ifndef __KSU_LEGACY_3_18_H
#define __KSU_LEGACY_3_18_H

#include <linux/kernel.h>
#include <linux/compat.h>
#include <linux/jump_label.h>

#ifndef __nocfi
#define __nocfi
#endif

struct static_key_false {
	struct static_key key;
};
#define DEFINE_STATIC_KEY_FALSE(name) \
	struct static_key_false name = { .key = STATIC_KEY_INIT_FALSE }
#define DECLARE_STATIC_KEY_FALSE(name) extern struct static_key_false name
#define static_branch_unlikely(x) static_key_false(&(x)->key)
#define static_key_enable(key)                  \
	do {                                    \
		if (!static_key_enabled(key))   \
			static_key_slow_inc(key); \
	} while (0)
#define static_key_disable(key)                 \
	do {                                    \
		if (static_key_enabled(key))    \
			static_key_slow_dec(key); \
	} while (0)

#endif
