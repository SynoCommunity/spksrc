"""Reading a recording in progress at its end gets data, not an empty reply.

A client playing a recording that is still being made catches up with it
and reads at the end of the file.  That end does not move steadily: the file
can stand still for half a second between writes.  fileRead used to return
no data then, and pvr.hts, which retries for about 500 ms, took the empty
read as the end of the stream: Kodi froze until the viewer tuned away.
fileRead now waits up to two seconds for a recording in progress to grow
(tvheadend#2468).

A recording of the channel is started; once its file holds some data, it is
read at its end for a minute, 64 KiB at a time as pvr.hts asks, without
retrying: every read must bring data.  The recording is removed afterwards,
its file with it.
"""
import time

from common import PASS, FAIL, ABSENT

NUMBER, TITLE = 42, "a recording in progress read at its end"
SID_TITLE = "recording in progress check"
READ_SECONDS = 60
CHUNK = 65536


def _call(h, seq, timeout=30, **kw):
    h.send(seq=seq, **kw)
    return h.wait(None, timeout=timeout, seq=seq)


def _recording_id(h, timeout=40):
    """The HTSP id of the entry, from the update the server sends once it
    records."""
    end = time.time() + timeout
    rec = None
    while time.time() < end:
        m = h.recv(2)
        if not m or m.get("method") not in ("dvrEntryAdd", "dvrEntryUpdate"):
            continue
        if SID_TITLE in (m.get("title") or ""):
            rec = m.get("id")
            if m.get("state") == "recording":
                return rec
    return rec


def _open(h, rec, timeout=40):
    """The file of the recording, once the recorder has created it."""
    end = time.time() + timeout
    seq = 100
    r = {}
    while time.time() < end:
        r = _call(h, seq, method="fileOpen", file="dvr/%d" % rec) or {}
        if r.get("id") is not None:
            return r["id"], None
        seq += 1
        time.sleep(2)
    return None, r.get("error", "no reply")


def _wait_for_data(h, fid, seq, timeout=40):
    end = time.time() + timeout
    while time.time() < end:
        r = _call(h, seq, method="fileStat", id=fid) or {}
        if (r.get("size") or 0) > 4 * CHUNK:
            return True
        time.sleep(2)
    return False


def run(ctx):
    now = int(ctx.now())
    h = ctx.connect()
    u = ctx.create_entry(start=now + 5, stop=now + READ_SECONDS + 120,
                         title={"eng": SID_TITLE}, start_extra=0, stop_extra=0)
    fid = None
    try:
        rec = _recording_id(h)
        if rec is None:
            return ABSENT, "the recording did not start (no free tuner?)"
        fid, error = _open(h, rec)
        if fid is None:
            return (ABSENT, "the recorder wrote no file in 40 s (%s): the DVR profile "
                            "wants a writable path" % error)
        if not _wait_for_data(h, fid, 11):
            return ABSENT, "the recording's file holds no data after 40 s"
        _call(h, 12, method="fileSeek", id=fid, offset=-CHUNK, whence="SEEK_END")
        reads = empty = 0
        longest = 0.0
        seq = 13
        end = time.time() + READ_SECONDS
        while time.time() < end:
            t = time.time()
            r = _call(h, seq, method="fileRead", id=fid, size=CHUNK) or {}
            longest = max(longest, time.time() - t)
            seq += 1
            reads += 1
            if not r.get("data"):
                empty += 1
        if empty:
            return (FAIL, "%d of %d reads at the end came back empty: a client takes that "
                          "for the end of the recording" % (empty, reads))
        return (PASS, "%d reads at the end in %d s, none empty, the longest wait %.1f s"
                      % (reads, READ_SECONDS, longest))
    finally:
        if fid is not None:
            try:
                _call(h, 9999, timeout=10, method="fileClose", id=fid)
            except OSError:
                pass
        try:
            h.s.close()
        except OSError:
            pass
        ctx.drop_entry(u)
