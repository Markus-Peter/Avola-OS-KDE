#!/usr/bin/bash
# Homebrew on first use (avola-brew). Nothing of Homebrew goes into the
# image; this checks the pieces and that the pinned release still exists with
# the pinned commit (so a first setup can't fail on a typo or a moved tag).
set -xeuo pipefail

chmod +x /usr/bin/avola-brew /usr/bin/brew
bash -n /usr/bin/avola-brew
bash -n /etc/profile.d/avola-brew.sh
test ! -e /home/linuxbrew/.linuxbrew      # nothing of Homebrew in the image

tag=$(sed -n 's/^BREW_TAG=//p' /usr/bin/avola-brew)
commit=$(sed -n 's/^BREW_COMMIT=//p' /usr/bin/avola-brew)
remote=$(git ls-remote https://github.com/Homebrew/brew "refs/tags/${tag}" "refs/tags/${tag}^{}" | awk '{print $1}' | tail -1)
echo "Homebrew ${tag}: pinned ${commit}, upstream ${remote}"
[[ ${remote} == "${commit}" ]]

# The PATH order: system first, Homebrew after
out=$(env -i PATH=/usr/bin:/bin bash -c 'mkdir -p /tmp/fakebrew/.linuxbrew/bin; . /etc/profile.d/avola-brew.sh; echo "$PATH"')
echo "PATH without brew set up: ${out}"
[[ ${out} == /usr/bin:/bin ]]
