# VM install test only (iso/test/test-iso.sh): the answers a person gives in the installer.
# What gets installed comes from the ISO's own avola-install.ks, the same as for a person.
lang en_US.UTF-8
keyboard --xlayouts=de
timezone Europe/Vienna --utc
ignoredisk --only-use=vda
zerombr
clearpart --all --initlabel --disklabel=gpt
autopart --type=btrfs --noswap
rootpw --lock
user --name=avola --password=avola-iso-test --plaintext --groups=wheel
%include /usr/share/avola/installer/avola-install.ks
poweroff
