#include <CL/cl.h>
#include <libclew/ocl_init.h>

#include <iostream>
#include <sstream>
#include <stdexcept>
#include <vector>

template<typename T>
std::string to_string(T value)
{
	std::ostringstream ss;
	ss << value;
	return ss.str();
}

void reportError(cl_int err, const std::string &filename, int line) {
	if (CL_SUCCESS == err) return;
	// Error codes: libs/clew/CL/cl.h:178
	// Navigate to file in CLion: Ctrl+Shift+N -> cl.h (or to the specific line: cl.h:178) -> Enter
	std::string message = "OpenCL error code " + to_string(err) + " encountered at " + filename + ":" + to_string(line);
	throw std::runtime_error(message);
}

#define OCL_SAFE_CALL(expr) reportError(expr, __FILE__, __LINE__)

std::string getPlatformInfoString(cl_platform_id platform, cl_platform_info param) {
	size_t size = 0;
	// First call: get size
	clGetPlatformInfo(platform, param, 0, nullptr, &size);
	// Second call: get value
	std::vector<char> buffer(size);
	clGetPlatformInfo(platform, param, size, buffer.data(), nullptr);
	return buffer.data();
}

std::string getDeviceInfoString(cl_device_id device, cl_device_info param) {
    size_t size = 0;
    clGetDeviceInfo(device, param, 0, nullptr, &size);
    std::vector<char> buffer(size);
    clGetDeviceInfo(device, param, size, buffer.data(), nullptr);
    return buffer.data();
}

template <typename T>
T getDeviceInfo(cl_device_id device, cl_device_info param) {
	T value;
	cl_int err = clGetDeviceInfo(device, param, sizeof(T), &value, nullptr);
	if (err != CL_SUCCESS) {
		throw std::runtime_error("clGetDeviceInfo failed");
	}
	return value;
}

std::string deviceTypeToString(const cl_device_type type) {
	return type & CL_DEVICE_TYPE_CPU         ? "CPU" :
	       type & CL_DEVICE_TYPE_GPU         ? "GPU" :
	       type & CL_DEVICE_TYPE_ACCELERATOR ? "ACCELERATOR" :
	       type & CL_DEVICE_TYPE_DEFAULT     ? "DEFAULT" :
	       "UNKNOWN";
}


int main() {
	// Пытаемся слинковаться с символами OpenCL API в runtime (using libs/clew)
	if (!ocl_init()) { throw std::runtime_error("Can't init OpenCL driver!"); }
	// Open https://registry.khronos.org/OpenCL/sdk/1.2/docs/man/xhtml/ (OpenCL 1.2 Reference Pages)
	//   or https://registry.khronos.org/OpenCL/sdk/2.2/docs/man/html/  (OpenCL 2.2 Reference Pages)
	// Left panel: "OpenCL Runtime" -> "Query Platform Info" -> "clGetPlatformIDs"
	// Read clGetPlatformIDs (3) Manual Page and check program logic
	cl_uint platformsCount = 0;
	OCL_SAFE_CALL(clGetPlatformIDs(0, nullptr, &platformsCount));
	std::cout << "Number of OpenCL platforms: " << platformsCount << std::endl;

	// Get all platform identificators
	std::vector<cl_platform_id> platforms(platformsCount);
	OCL_SAFE_CALL(clGetPlatformIDs(platformsCount, platforms.data(), nullptr));

	for (int platformIndex = 0; platformIndex < platformsCount; ++platformIndex) {
		std::cout << "Platform #" << (platformIndex + 1) << "/" << platformsCount << std::endl;
		cl_platform_id platform = platforms[platformIndex];
		// TODO 1.2  - названием платформы
		std::cout << "    Platform name: " << getPlatformInfoString(platforms[platformIndex], CL_PLATFORM_NAME) << "\n";

		// TODO 1.3 - вендор платформы
		std::cout << "    Platform vendor: " << getPlatformInfoString(platforms[platformIndex], CL_PLATFORM_VENDOR) << "\n";
		std::cout << "    Platform Version: " << getPlatformInfoString(platforms[platformIndex], CL_PLATFORM_VERSION) << "\n";
		// TODO 2.1
		// Get all devices (per platform). See "OpenCL Runtime" -> "Query Devices"
		cl_uint numDevices = 0;
		OCL_SAFE_CALL(clGetDeviceIDs(platform, CL_DEVICE_TYPE_ALL, 0, nullptr, &numDevices));
		std::vector<cl_device_id> devices(numDevices);
		clGetDeviceIDs(platform, CL_DEVICE_TYPE_ALL, numDevices, devices.data(), nullptr);

		for (int dIdx = 0; dIdx < numDevices; ++dIdx) {
			auto name    = getDeviceInfoString(devices[dIdx], CL_DEVICE_NAME);
			auto vendor  = getDeviceInfoString(devices[dIdx], CL_DEVICE_VENDOR);
			auto version = getDeviceInfoString(devices[dIdx], CL_DEVICE_VERSION);
			auto driver  = getDeviceInfoString(devices[dIdx], CL_DRIVER_VERSION);

			cl_device_type type =  getDeviceInfo<cl_device_type>(devices[dIdx], CL_DEVICE_TYPE);
			cl_ulong localMem =	   getDeviceInfo<cl_ulong>(devices[dIdx], CL_DEVICE_LOCAL_MEM_SIZE);
			cl_ulong globalMem =   getDeviceInfo<cl_ulong>(devices[dIdx], CL_DEVICE_GLOBAL_MEM_SIZE);
			cl_uint computeUnits = getDeviceInfo<cl_uint>(devices[dIdx], CL_DEVICE_MAX_COMPUTE_UNITS);
			cl_uint clockFreq =    getDeviceInfo<cl_uint>(devices[dIdx], CL_DEVICE_MAX_CLOCK_FREQUENCY);

			std::string devStr = "  Device " + std::to_string(dIdx);
			std::cout << devStr << " Name:           " << name << "\n";
			std::cout << devStr << " Version:        " << version << "\n";
			std::cout << devStr << " Driver:         " << driver << "\n";
			std::cout << devStr << " Type:           " << deviceTypeToString(type) << "\n";
			std::cout << devStr << " Compute Units:  " << computeUnits << "\n";
			std::cout << devStr << " Clock (MHz):    " << clockFreq << "\n";
			std::cout << devStr << " Local Mem:      " << (localMem / 1024) << " kB\n";
			std::cout << devStr << " Global Mem:     " << (globalMem / (1024 * 1024)) << " MB\n\n";
		}
		/*
		build$ ./enumDevices
		Number of OpenCL platforms: 1
		Platform #1/1
		    Platform name: AMD Accelerated Parallel Processing
		    Platform vendor: Advanced Micro Devices, Inc.
		    Platform Version: OpenCL 2.1 AMD-APP (3581.0)
		  Device 0 Name:           gfx1034
		  Device 0 Version:        OpenCL 2.0
		  Device 0 Driver:         3581.0 (HSA1.1,LC)
		  Device 0 Type:           GPU
		  Device 0 Compute Units:  8
		  Device 0 Clock (MHz):    2975
		  Device 0 Local Mem:      64 kB
		  Device 0 Global Mem:     4080 MB
		*/
	}

	return 0;
}
