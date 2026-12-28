#pragma once
namespace posters {
// The only cross-host resource is a public flat poster filename. Reject escapes,
// path separators, dot segments and any embedded search or fragment.
inline bool publicPath(const char *s) {
    if (!s) return false;
    for (const char *p="/posters/"; *p; ++p) if (*s++ != *p) return false;
    if (!*s || *s=='.') return false;
    for (; *s; ++s) {
        char c = *s;
        if (c=='.' && s[1]!='.') continue;
        if (c=='_' || c=='-' || (c>='a' && c<='z') || (c>='A' && c<='Z') || (c>='0' && c<='9')) continue;
        return false;
    }
    return true;
}
inline bool shouldRetry(bool alternate, unsigned attempt, bool error, int status) {
    if (attempt || status==429) return false;
    return alternate || error || status==408 || status>=500 || (status>=200 && status<300);
}
}
