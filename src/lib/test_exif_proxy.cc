#include "ExifProxy.h"

#include <cassert>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <iostream>
#include <string>
#include <sys/stat.h>
#include <unistd.h>

namespace {

void usage(const char* argv0)
{
    std::cerr
        << "Usage: " << argv0 << " -f <file.nef> -t <test> [-k]\n"
        << "Tests:\n"
        << "  read      Read rating & print stars + ExifProxy dump\n"
        << "  set-max   Update rating to 5 (MAX) and verify\n"
        << "  reset     Clear/unset rating (UNSET / 0) and verify\n"
        << "  flip      Call fliprating() once and print before/after\n"
        << "  all       Run read -> set-max -> flip -> reset sequence\n"
        << "Options:\n"
        << "  -k        Do not fail on mtime check / keep file in place\n";
}

std::string starsFor(int n)
{
    static constexpr const char* SOLID = "\xE2\x98\x85"; // ★
    static constexpr const char* OPEN  = "\xE2\x98\x86"; // ☆
    std::string out;
    for (int i = 0; i < 5; ++i) {
        out += (i < n) ? SOLID : OPEN;
    }
    return out;
}

int runRead(const std::string& file)
{
    ExifProxy proxy("exifproxy-test");
    proxy.ref(file.c_str());
    const char* r = proxy.rating();
    std::cout << "[read] file=" << file << " stars=" << (r ? r : "<null>") << "\n";
    std::cout << "[dump] " << proxy << "\n";
    return (r != nullptr) ? 0 : 1;
}

int runSetMax(const std::string& file, bool keepMtime)
{
    struct stat beforeSt{};
    if (stat(file.c_str(), &beforeSt) != 0) {
        std::perror("stat before");
        return 1;
    }

    ExifProxy proxy("exifproxy-test");
    proxy.ref(file.c_str());
    std::cout << "[set-max] before=" << (proxy.rating() ? proxy.rating() : "<null>") << "\n";

    if (!proxy.rate(ExifProxy::Rating::FIVE)) {
        std::cerr << "[set-max] rate(FIVE) returned false\n";
        return 1;
    }

    struct stat afterSt{};
    if (stat(file.c_str(), &afterSt) != 0) {
        std::perror("stat after");
        return 1;
    }
    if (keepMtime && beforeSt.st_mtime != afterSt.st_mtime) {
        std::cerr << "[set-max] mtime changed\n";
        return 1;
    }

    proxy.ref(nullptr); // force reload from disk
    proxy.ref(file.c_str());
    const char* r = proxy.rating();
    std::cout << "[set-max] after_reload=" << (r ? r : "<null>") << "\n";
    return (r && std::strcmp(r, starsFor(5).c_str()) == 0) ? 0 : 1;
}

int runReset(const std::string& file)
{
    ExifProxy proxy("exifproxy-test");
    proxy.ref(file.c_str());
    std::cout << "[reset] before=" << (proxy.rating() ? proxy.rating() : "<null>") << "\n";

    if (!proxy.rate(ExifProxy::Rating::UNSET)) {
        std::cerr << "[reset] rate(UNSET) returned false\n";
        return 1;
    }

    proxy.ref(nullptr); // force reload from disk
    proxy.ref(file.c_str());
    const char* r = proxy.rating();
    std::cout << "[reset] after_reload=" << (r ? r : "<null>") << "\n";
    return (r && std::strcmp(r, starsFor(0).c_str()) == 0) ? 0 : 1;
}

int runFlip(const std::string& file)
{
    ExifProxy proxy("exifproxy-test");
    proxy.ref(file.c_str());
    const char* before = proxy.rating();
    std::cout << "[flip] before=" << (before ? before : "<null>") << "\n";

    if (!proxy.fliprating()) {
        std::cerr << "[flip] fliprating() returned false\n";
        return 1;
    }

    proxy.ref(nullptr);
    proxy.ref(file.c_str());
    const char* after = proxy.rating();
    std::cout << "[flip] after_reload=" << (after ? after : "<null>") << "\n";
    return (after != nullptr) ? 0 : 1;
}

} // namespace

int main(int argc, char** argv)
{
    std::string file;
    std::string test = "read";
    bool keepMtime = true;

    int opt;
    while ((opt = getopt(argc, argv, "f:t:kh")) != -1) {
        switch (opt) {
            case 'f': file = optarg; break;
            case 't': test = optarg; break;
            case 'k': keepMtime = false; break;
            case 'h':
            default:
                usage(argv[0]);
                return (opt == 'h') ? 0 : 1;
        }
    }

    if (file.empty()) {
        usage(argv[0]);
        return 1;
    }

    if (test == "read")    return runRead(file);
    if (test == "set-max") return runSetMax(file, keepMtime);
    if (test == "reset")   return runReset(file);
    if (test == "flip")    return runFlip(file);
    if (test == "all") {
        int rc = runRead(file);
        if (rc == 0) rc = runSetMax(file, keepMtime);
        if (rc == 0) rc = runFlip(file);
        if (rc == 0) rc = runReset(file);
        return rc;
    }

    std::cerr << "Unknown test: " << test << "\n";
    usage(argv[0]);
    return 1;
}
