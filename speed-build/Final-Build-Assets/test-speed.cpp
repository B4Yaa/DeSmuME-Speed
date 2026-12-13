#include <cassert>
#include <cstdio>
#include <map>
#include <string>
using u64=unsigned long long;
static const u64 core_desiredfps=3920763;
static u64 desiredfps=core_desiredfps;
static float desiredspf=65536.0f/core_desiredfps;
const char* IniName="test";
std::map<std::string,int> ini;
unsigned GetPrivateProfileInt(const char*,const char* key,int d,const char*) {return ini.count(key)?ini[key]:d;}
void WritePrivateProfileInt(const char*,const char* key,int value,const char*) {ini[key]=value;}
struct Driver { template<class... T> void AddLine(const char*,T...) {} } obj;
Driver* driver=&obj;
// Preserve the original ladder and add six faster targets.
static const int addedSpeedSteps = 6;
static const u64 desiredFpsScalers [] = {
	4096, // 1600%
	3072, // 1200%
	2560, // 1000%
	2048, // 800%
	1536, // 600%
	1280, // 500%
	1024, // 400%
	512, // 200%
	448, // 175%
	384, // 150%
	320, // 125%
	256, // 100%
	192,
	128, // 50%
	96,
	64, // 25%
	42,
	32,
	16,
};
static const int speedStepCount = sizeof(desiredFpsScalers)/sizeof(desiredFpsScalers[0]);
static int desiredFpsScalerIndex = 5 + addedSpeedSteps;

static void ApplySpeedIndex(int index)
{
	if(index < 0 || index >= speedStepCount)
		index = 5 + addedSpeedSteps;
	desiredFpsScalerIndex = index;
	desiredfps = core_desiredfps * desiredFpsScalers[index] / 256;
	desiredspf = 65536.0f / desiredfps;
}

static void LoadSpeedIndex()
{
	// Separate key: old executables can still interpret their own settings.
	int index = (int)GetPrivateProfileInt("Video", "Extended FPS Scaler Index", -1, IniName);
	if(index == -1)
	{
		int legacy = (int)GetPrivateProfileInt("Video", "FPS Scaler Index", 5, IniName);
		if(legacy < 0 || legacy >= speedStepCount - addedSpeedSteps)
			legacy = 5;
		index = legacy + addedSpeedSteps;
	}
	ApplySpeedIndex(index);
}

static void SetSpeedIndex(int index)
{
	if(index < 0 || index >= speedStepCount || index == desiredFpsScalerIndex)
		return;
	ApplySpeedIndex(index);
	double multiplier = desiredFpsScalers[index]/256.0;
	printf("Throttle target: %gx\n", multiplier);
	driver->AddLine("Target speed: %gx", multiplier);
	WritePrivateProfileInt("Video", "Extended FPS Scaler Index", index, IniName);
}

void IncreaseSpeed(void) { SetSpeedIndex(desiredFpsScalerIndex - 1); }
void DecreaseSpeed(void) { SetSpeedIndex(desiredFpsScalerIndex + 1); }
int main(){
 LoadSpeedIndex(); assert(desiredFpsScalers[desiredFpsScalerIndex]==256);
 for(int i=0;i<30;i++) IncreaseSpeed(); assert(desiredFpsScalerIndex==0); assert(desiredfps==core_desiredfps*16);
 for(int i=0;i<30;i++) DecreaseSpeed(); assert(desiredFpsScalerIndex==speedStepCount-1);
 for(int i=0;i<13;i++){ini.clear();ini["FPS Scaler Index"]=i;LoadSpeedIndex();assert(desiredFpsScalerIndex==i+6);}
 ini.clear(); ini["FPS Scaler Index"]=999; LoadSpeedIndex();assert(desiredfps==core_desiredfps);
 ini["Extended FPS Scaler Index"]=-2;LoadSpeedIndex();assert(desiredfps==core_desiredfps);
 ini["Extended FPS Scaler Index"]=0;LoadSpeedIndex();assert(desiredfps==core_desiredfps*16);
 assert(ini["FPS Scaler Index"]==999);
 puts("PASS: bounds, legacy migration, persistence, target rates");
}
