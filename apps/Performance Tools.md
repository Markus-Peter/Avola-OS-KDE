---
name: Performance Tools
source: rpm
id: [bcc, bpftrace, bpftop, trace-cmd, iotop-c, sysprof, tiptop, nicstat]
edition: dx
hardware: [all]
---
Tracing and profiling (eBPF, ftrace, per-process I/O, perf counters, Sysprof with its system
daemon) – kernel access as root, so in the image. From Bluefin DX's list (Markus 2026-12-20: every app Bluefin dx has and Avola dx lacks – in the image when it needs the kernel, a system service, a device or a login shell; otherwise through PTLA-portal). `strace` and `gdb` are in Development Tools.
