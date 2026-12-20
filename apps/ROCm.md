---
name: ROCm
source: rpm
id: [rocm-hip, rocm-opencl, rocm-smi, rocminfo]
edition: dx
hardware: [amd, tuxedo]
---
AMD's GPU compute stack (HIP, OpenCL, rocm-smi) for local AI next to Vulkan – talks to the kernel
driver (/dev/kfd), so in the image; only on AMD hardware (TUXEDO = AMD). From Bluefin DX's list (Markus 2026-12-20: every app Bluefin dx has and Avola dx lacks – in the image when it needs the kernel, a system service, a device or a login shell; otherwise through PTLA-portal). `avola-groups` puts
admins into `render` (GPU compute access – not root-equivalent). Large: check the image size after
the build.
