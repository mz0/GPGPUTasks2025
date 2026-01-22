#!/bin/sh
# Bash/Dash: -e Exit immediately on failure; -v Print input lines (verbose).
set -ev

sudo apt update
sudo apt install -yq graphicsmagick-libmagick-dev-compat # we need Magick++.h so that CImg.h can load JPG files

install_prefix=/usr/local
googletest_version=1.10.0
googletest_zip=release-${googletest_version}.zip
googletest_url=https://github.com/google/googletest/archive/refs/tags/${googletest_zip}
# release-1.10.0.zip - 1,146,687 Bytes - 2019-10-03 18:52  googletest-release-1.10.0/

googletest_install() {
  echo "Installing googletest"
  googletest_dir=googletest-release-${googletest_version}
  unzip ${googletest_zip}
  rm ${googletest_zip}
  cd ${googletest_dir}
  mkdir releasebuild && cd releasebuild

  cmake -Wno-dev -DCMAKE_BUILD_TYPE=RelWithDebInfo -DCMAKE_INSTALL_PREFIX=${install_prefix} ..
  sudo make install && cd ../../ && rm -rf ${googletest_dir}
}
# time make install : real  11.755s

echo "Downloading googletest sources" # curl -fsSRLo $googletest_zip $googletest_url
wget -q ${googletest_url} \
  && googletest_install \
  && echo googletest intalled into ${install_prefix}
