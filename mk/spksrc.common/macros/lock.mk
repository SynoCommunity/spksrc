###############################################################################
# spksrc.common/macros/lock.mk
#
# Keeping two makes out of the same work: one download per file, one rustup at a time.
###############################################################################

# Macros: hold a lock around the commands of a recipe
#
#   $(call LOCK,<path>) ; <commands> ; $(call UNLOCK,<path>)
#
# <path>.lock is there while the lock is held or waited for, on file descriptor 9. The
# recipe fails after FLOCK_TIMEOUT seconds of waiting.
#
# Its holder deletes the file when done. Who was waiting then gets the lock of a deleted
# file, a newcomer that of a new one: hence the test, and starting over. flock -u, as closing
# 9 alone leaves the lock to a process still running in the background (git's maintenance).
#
# One at a time in a shell; a make run while it is held may take another.
ifeq ($(strip $(FLOCK_TIMEOUT)),)
FLOCK_TIMEOUT = 300
endif

LOCK = mkdir -p "$(dir $(1))" ; \
       while : ; do \
           exec 9> "$(1).lock" ; \
           flock --timeout $(FLOCK_TIMEOUT) --exclusive 9 || exit 1 ; \
           [ "$(1).lock" -ef /dev/fd/9 ] && break ; \
       done

UNLOCK = rm -f "$(1).lock" ; flock -u 9 ; exec 9>&-
