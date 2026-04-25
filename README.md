# ocnodes

Tiny remote-shell daemon + client for **OpenComputers** (Minecraft mod) on **OpenOS**. Companion to [OCClaude](https://github.com/Spirutural/occlaude) — lets a central machine drive shell commands on remote OC computers across the modem network, including across dimensions via linked-card relays.

No auth, plain modem packets. Built for a private server where the operator trusts every box on the network.

## What's in the box

| Component                  | What it does                                                  |
|----------------------------|---------------------------------------------------------------|
| `bin/ocnoded.lua`          | Foreground daemon launcher (use `rc` for boot-start instead)  |
| `bin/ocsh.lua`             | Manual client: `ocsh <alias> "<cmd>"`                          |
| `lib/ocnet/proto.lua`      | Wire constants + request-id generator                         |
| `lib/ocnet/transport.lua`  | Modem helpers (open, send, wait-for-response)                 |
| `lib/ocnet/aliases.lua`    | Parser for `/home/.ocnodes`                                   |
| `lib/ocnet/server.lua`     | Daemon engine (start/stop, request handler, output chunking)  |
| `lib/ocnet/client.lua`     | High-level `ocnet.exec(alias, cmd, timeout)`                  |
| `etc/rc.d/ocnoded.lua`     | OpenOS rc service file                                        |

Installed everywhere; the central machine is just "the one with `/home/.ocnodes` filled in and OCClaude installed alongside."

## Wire format

Native OC modem multi-value packets on **port 22**:

```
request   :  "req",  request_id, command
response  :  "out",  request_id, seq, is_final, payload, exit_code_or_nil
```

- `request_id` is 16 hex chars, generated client-side per request.
- Output is chunked at ~6KB (under the default 8KB modem packet cap).
- `seq` starts at 1; chunks are reassembled by index. `is_final=true` carries the exit code.

If you're running Computronics and have advanced network cards with bigger packet caps, you can bump `proto.MAX_CHUNK` for fewer round trips.

## Hardware

**Every machine** (central + each node):

- CPU + RAM tier 1 minimum (works fine on cheap hardware)
- An **HDD**: tier 1 (1MB) is plenty — ocnodes' on-disk footprint is < 10 KB
- At least one **modem** of some kind:
  - Wireless modem: same-dimension comms by UUID
  - Linked card: cross-dimensional, talks only to its bound pair

**Cross-dim setup** (e.g. central in overworld, crops in personal dim):

- Central machine: one linked card per remote dimension, paired with a relay's linked card on the other side
- Remote dimension: a **Relay** block holding the matching linked card + a wireless modem; relay rebroadcasts transparently
- Node computers in that dimension: just a wireless modem each

## Install

### Online install (machine has an internet card)

```sh
wget https://raw.githubusercontent.com/Spirutural/ocnodes/main/install.lua
install.lua https://raw.githubusercontent.com/Spirutural/ocnodes/main
```

### Offline install via floppy (for nodes without an internet card)

ocnodes is < 10 KB total — fits on any floppy.

**Step 1.** On a machine that *does* have an internet card (e.g. the central machine), insert a blank floppy and find its mount point:

```sh
ls /mnt/                       # the floppy is one of these dirs
# e.g. /mnt/abcd1234/
```

Then build the floppy in one shot:

```sh
wget https://raw.githubusercontent.com/Spirutural/ocnodes/main/install.lua
install.lua https://raw.githubusercontent.com/Spirutural/ocnodes/main --to /mnt/abcd1234
```

The `--to` flag tells `install.lua` to copy files into the target dir in repo-mirror layout instead of installing to system paths. It's now a self-contained floppy.

**Step 2.** Eject. Insert into the node. Run:

```sh
ls /mnt/                       # find the floppy on this machine
/mnt/abcd1234/install.lua /mnt/abcd1234
```

(Local-path mode — `install.lua` detects the non-`http` argument and reads from disk instead of trying to fetch.)

### Start the daemon (on every node)

```sh
rc enable ocnoded     # autostart on boot
rc start ocnoded      # start now
rc status ocnoded     # should print "running"
```

### Update

Same command as install. URL mode for online machines, floppy for offline ones. Manifest is self-listed, so re-running pulls a fresh `install.lua` along with everything else.

## Configure aliases (central machine only)

Create `/home/.ocnodes` with one line per remote node:

```
# alias       via                                    address
crop_alpha    wireless                               c1d2e3f4-5678-90ab-cdef-1122334455a0
crop_beta     linked:9a8b7c6d-5e4f-30a1-b2c3-d4e5f6 7e6d5c4b-3a2918-...
sorter_main   wireless                               1a2b3c4d-...
```

- `via wireless` — dispatch through this machine's first wireless modem.
- `via linked:<local_modem_addr>` — dispatch through the named linked card on this machine. Useful when the target lives in another dimension behind a relay.

The `address` column is always the **target node's modem address**, not the relay's. The relay routes transparently.

To find a node's modem address, run on that node:

```sh
components | grep modem
```

## Use it

```sh
ocsh sorter_main "ls /home"
ocsh crop_alpha "df"
ocsh -t 60 some_remote "wget https://example.com/big-file"   # 60s timeout
ocsh --list                                                  # list defined aliases
```

Exit code from the remote command propagates: `ocsh` exits with the same code, and stderr gets a `[exit N]` line if non-zero.

## With OCClaude

When [OCClaude](https://github.com/Spirutural/occlaude) is installed on the same machine and ocnodes is on its `package.path`, OCClaude picks up a `remote_bash` tool automatically — Claude can dispatch shell commands to any aliased node. Same alias config, same protocol; OCClaude just calls `ocnet.client.exec` under the hood.

## Limitations

- **Synchronous handler.** While `ocnoded` runs a command on a node, it doesn't accept new requests on that node. Fine for short commands. If you start running 30-second wgets across many nodes, queue them client-side or move to threaded handlers (OpenOS has a `thread` API).
- **No auth.** Anything on your modem network can issue commands. Don't enable on a server where you don't control all the OC machines. Mitigate by using linked cards (only the paired card can talk) or a private wireless port.
- **Output buffered.** Long-running commands' output isn't streamed — you wait for completion. Fine for `ls`, slow for `wget`.
