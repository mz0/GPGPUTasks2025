#!/bin/bash

# exit script on failure
set -ev

sudo apt update
sudo apt install -yq build-essential pkg-config libx11-dev libxrandr-dev # to fix #include <X11/extensions/Xrandr.h> when compiling Vulkan-Loader

sudo apt install -yq libx11-xcb-dev libxkbcommon-dev libxrandr-dev libegl1-mesa-dev # TODO do we need it!?
# fix "The following required packages were not found: - wayland-client" when compiling Validation-Layers
# https://github.com/KhronosGroup/Vulkan-ValidationLayers/blob/vulkan-sdk-1.3.296.0/BUILD.md
sudo apt-get install libwayland-dev xorg-dev

install_prefix=/usr/local
vulkan_sdk_version=1.3.296

do_vulkan_headers() {
  local vulkan_headers_version=${vulkan_sdk_version}
  local vlkh=Vulkan-Headers-${vulkan_headers_version}
  local zip=${vlkh}.zip
  wget https://github.com/KhronosGroup/Vulkan-Headers/archive/refs/tags/v${vulkan_headers_version}.zip -O ${zip}
  echo "Installing $vlkh"
  unzip ${zip}
  rm ${zip}
  cd ${vlkh}
  rm -rf releasebuild
  mkdir releasebuild
  cd releasebuild
  cmake -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=${install_prefix} ..
  sudo make install
  cd ../..
  rm -rf ${vlkh}

  sudo mkdir -p ${install_prefix}/include/vma
  sudo chown "$USER" ${install_prefix}/include/vma
  wget https://raw.githubusercontent.com/GPUOpen-LibrariesAndSDKs/VulkanMemoryAllocator/19b940e864bd3a5afb3c79e3c6788869d01a19eb/include/vk_mem_alloc.h -O vk_mem_alloc.h
  mv vk_mem_alloc.h ${install_prefix}/include/vma/vk_mem_alloc.h
}

do_vulkan_loader() {
  local vulkan_loader_version=${vulkan_sdk_version}
  local name=Vulkan-Loader-${vulkan_loader_version}
  local zip=${name}.zip
  wget https://github.com/KhronosGroup/Vulkan-Loader/archive/refs/tags/v${vulkan_loader_version}.zip -O ${zip}
  echo "Installing $name"
  unzip ${zip}
  rm ${zip}
  cd ${name}
  mkdir releasebuild
  cd releasebuild
  cmake -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=${install_prefix} -DVULKAN_HEADERS_INSTALL_DIR=${install_prefix} ..
  sudo make install
  cd ../..
  rm -rf ${name}
}

do_glslc() {
  wget https://github.com/google/shaderc/archive/v2020.2.zip
  echo "Installing glslc shaders compiler"
  unzip v2020.2.zip
  cd shaderc-2020.2/third_party
  wget https://github.com/KhronosGroup/SPIRV-Headers/archive/1.5.3.reservations1.zip
  unzip 1.5.3.reservations1.zip
  rm -rf spirv-headers
  mv SPIRV-Headers-1.5.3.reservations1 spirv-headers
  wget https://github.com/KhronosGroup/SPIRV-Tools/archive/v2020.4.zip
  unzip v2020.4.zip
  mv SPIRV-Tools-2020.4/ spirv-tools
  wget https://github.com/KhronosGroup/glslang/archive/SDK-candidate-26-Jul-2020.zip
  unzip SDK-candidate-26-Jul-2020.zip
  mv glslang-SDK-candidate-26-Jul-2020 glslang
  cd ..
  rm -rf build
  mkdir build
  cd build
  cmake .. -DCMAKE_BUILD_TYPE=Release -DSHADERC_SKIP_TESTS=TRUE
  make -j4
  sudo touch ${install_prefix}/bin/glslc
  sudo chown "$USER" ${install_prefix}/bin/glslc
  cp glslc/glslc ${install_prefix}/bin/
  chmod +x ${install_prefix}/bin/glslc
  cd ../..
  rm v2020.2.zip
  rm -rf shaderc-2020.2
}

do_vvl() {
  local vulkan_validation_layers_version=${vulkan_sdk_version}
  local url=https://github.com/KhronosGroup/Vulkan-ValidationLayers/archive/refs/tags/v${vulkan_validation_layers_version}.zip
  local vvl=Vulkan-ValidationLayers-${vulkan_validation_layers_version}
  local zip=${vvl}.zip
  wget ${url} -O ${zip}
  echo "Installing $vvl"
  unzip ${zip} && rm ${zip}
  cd ${vvl}
  mkdir -p releasebuild
  cd releasebuild
  cmake -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=${install_prefix} -DUPDATE_DEPS=ON -DBUILD_WERROR=ON -DBUILD_TESTS=OFF ..
  sudo touch /usr/lib/libVkLayer_khronos_validation.so
  sudo chown "$USER" /usr/lib/libVkLayer_khronos_validation.so
  sudo make -j4 install
  cp ${install_prefix}/lib/libVkLayer_khronos_validation.so /usr/lib/
  cd ../..
  rm -rf ${vvl}
  # TODO drop sudo on make install -> (what else?)
  # /usr/local/share/vulkan/explicit_layer.d
  # /usr/local/share/vulkan/explicit_layer.d/VkLayer_khronos_validation.json
  # /usr/local/lib/libVkLayer_khronos_validation.so
}

do_spirv_reflect() {
  local vulkan_spirv_reflect_version=${vulkan_sdk_version}
  local spirvr=SPIRV-Reflect-${vulkan_spirv_reflect_version}
  local zip=${spirvr}.zip
  local dir=SPIRV-Reflect-vulkan-sdk-${vulkan_spirv_reflect_version}.0
  local url=https://github.com/KhronosGroup/SPIRV-Reflect/archive/refs/tags/vulkan-sdk-${vulkan_spirv_reflect_version}.0.zip

  wget $url -O ${zip}
  echo "Installing Vulkan $spirvr"
  unzip ${zip}
  rm ${zip}
  cd ${dir}
  rm -rf releasebuild
  mkdir releasebuild
  cd releasebuild
  cmake -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=${install_prefix} ..
  sudo touch           ${install_prefix}/bin/{spirv-reflect,spirv-reflect-pp}
  sudo chown "${USER}" ${install_prefix}/bin/{spirv-reflect,spirv-reflect-pp}
  sudo touch           /usr/local/lib/libVkLayer_khronos_validation.so
  sudo chown "${USER}" /usr/local/lib/libVkLayer_khronos_validation.so
  make -j4 install
  cd ../..
  rm -rf ${dir}
}

# Parse script arguments to skip validation layers if --no-validation-layers is present
SKIP_VALIDATION_LAYERS=0
for arg in "$@"; do
  [ "$arg" = "--no-validation-layers" ] && SKIP_VALIDATION_LAYERS=1
done

do_vulkan_headers
do_vulkan_loader
do_glslc
if [ ${SKIP_VALIDATION_LAYERS} -eq 0 ]; then
  do_vvl
else
  echo "Skipping Vulkan Validation Layers"
fi
do_spirv_reflect
