---
name: Office Network and Domain Login
source: rpm
id: [samba, samba-winbind-clients, samba-winbind-modules, samba-dcerpc, samba-ldb-ldap-modules, sssd-nfs-idmap, krb5-workstation, adcli, oddjob-mkhomedir, davfs2, autofs]
edition: dx
hardware: [all]
---
Windows shares and folder sharing from Dolphin (Samba – Dolphin's "Share" tab uses it), company
logins (Kerberos, Active Directory join with adcli/winbind/sssd), WebDAV mounts (davfs2) and
automounts (autofs). System services and PAM/NSS, so in the image. From Bluefin DX's list (Markus 2026-12-20: every app Bluefin dx has and Avola dx lacks – in the image when it needs the kernel, a system service, a device or a login shell; otherwise through PTLA-portal). The Samba server
(`smb`) and autofs stay off until enabled.
