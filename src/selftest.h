#ifndef SELFTEST_H
#define SELFTEST_H

#include <QString>

class NavidromeClient;

// Headless API check: logs in, walks every library endpoint used by the UI and
// verifies that cover art and audio streams are reachable.
int runSelfTest(NavidromeClient &client, const QString &server,
                const QString &user, const QString &pass);

#endif // SELFTEST_H
