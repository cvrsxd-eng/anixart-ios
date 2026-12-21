#pragma once
// Shared by the iOS player and the local playback tests. All times are seconds.
namespace playback {
inline bool valid(double t) { return t >= 0 && t < 1e9; }
inline double clamp(double t, double duration) {
    if (!valid(t)) return 0;
    return valid(duration) && duration > 0 && t > duration ? duration : t;
}
inline double resume(double saved, double duration) {
    if (!valid(saved) || saved < 3) return 0;
    if (valid(duration) && duration > 0 && (saved >= duration || duration - saved <= 5)) return 0;
    return saved;
}
inline int resolution(const char *label) {
    if (!label) return 0;
    int n = 0;
    for (; *label; ++label) {
        if (*label >= '0' && *label <= '9') {
            n = n * 10 + (*label - '0');
            if (n > 8640) return 0;
        } else if (n) break;
    }
    return n >= 144 ? n : 0;
}
// Prefer the best stream up to the requested cap, otherwise the smallest above it.
inline int rank(int quality, int cap) {
    if (!quality) return 0;
    if (!cap || quality <= cap) return 10000 + quality;
    return 10000 - quality;
}
inline double speed(double value) { return value >= 0.5 && value <= 2.0 ? value : 1.0; }
inline int step(int value) { return value == 5 || value == 15 || value == 30 ? value : 10; }
inline int opening(int value) { return value == 60 || value == 75 || value == 120 ? value : 90; }
inline bool hasNext(long index, long count) { return index >= 0 && index < count-1; }
}
