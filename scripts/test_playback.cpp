#include "../anixart-ios/Releases/PlaybackRules.hpp"
#define CHECK(rule) do { if (!(rule)) return __LINE__; } while (false)
extern "C" int check() {
    using namespace playback;
    CHECK(!valid(__builtin_nan("")) && !valid(__builtin_inf()));
    CHECK(clamp(-4, 20) == 0 && clamp(30, 20) == 20);
    CHECK(resume(2, 60) == 0 && resume(55, 60) == 0);
    CHECK(resume(30, 60) == 30 && resume(31, 0) == 31);
    CHECK(resolution("HD 720p") == 720 && resolution("Auto") == 0);
    CHECK(rank(720, 720) > rank(1080, 720));
    CHECK(rank(1080, 720) > rank(2160, 720));
    CHECK(rank(1080, 0) > rank(720, 0));
    CHECK(speed(3) == 1 && speed(1.5) == 1.5);
    CHECK(opening(0) == 90 && opening(75) == 75);
    CHECK(step(0) == 10 && step(30) == 30);
    CHECK(jump(0.49, 0) == -10 && jump(0.51, 0) == 10);
    CHECK(clamp(4 + jump(0.1, 10), 120) == 0);
    CHECK(clamp(115 + jump(0.9, 10), 120) == 120);
    CHECK(42 + jump(0.7, 0) + jump(0.7, 0) == 62);
    CHECK(!hasNext(0, 0) && !hasNext(1, 2) && hasNext(0, 2));
    CHECK(!expired(0,100) && !expired(101,100) && expired(100,100));
    CHECK(stopAtEnd(true,0,50) && !stopAtEnd(false,100,50) && stopAtEnd(false,100,101));
    CHECK(switchPosition(40,70,true,false) == 40);
    CHECK(switchPosition(40,70,true,true) == 70);
    CHECK(switchPosition(__builtin_nan(""),70,true,false) == 70);
    CHECK(switchPosition(0,90,false,false) == 90);
    CHECK(scrubTarget(200,.5,1200) == 290 && scrubTarget(5,-.5,1200) == 0);
    CHECK(scrubTarget(45,.5,60) == 60 && scrubTarget(20,.5,60) == 50);
    return 0;
}
int main() { return check(); }
