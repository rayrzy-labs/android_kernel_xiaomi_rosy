/* Force-included on kernels older than 4.2, which lack these helpers. */
#ifndef __KSU_LEGACY_3_18_H
#define __KSU_LEGACY_3_18_H

#include <linux/kernel.h>
#include <linux/compat.h>
#include <linux/dcache.h>
#include <linux/fs.h>
#include <linux/jump_label.h>
#include <linux/string.h>

#ifndef __nocfi
#define __nocfi
#endif

#ifndef ALIGN_DOWN
#define ALIGN_DOWN(x, a) ((x) & ~((typeof(x))(a) - 1))
#endif

#ifndef in_compat_syscall
#define in_compat_syscall() is_compat_task()
#endif

/* set_groups() sorts the list itself on this kernel */
#define groups_sort(group_info) do { } while (0)

static inline bool d_is_reg(const struct dentry *dentry)
{
	return dentry->d_inode && S_ISREG(dentry->d_inode->i_mode);
}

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

static inline ssize_t strscpy_pad(char *dest, const char *src, size_t count)
{
	ssize_t written = strscpy(dest, src, count);

	if (written >= 0 && (size_t)written + 1 < count)
		memset(dest + written + 1, 0, count - written - 1);
	return written;
}

#endif
