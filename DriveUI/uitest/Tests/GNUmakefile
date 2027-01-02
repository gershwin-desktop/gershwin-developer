# __GENERATED__ makefile marker
#

include $(GNUSTEP_MAKEFILES)/common.make
GNUSTEP_INSTALLATION_DOMAIN = SYSTEM

GNUSTEP_OBJ_DIR=./obj

# uitest_tests - the canonical DriveUI UI test harness.  Builds and runs every
# .uitest script found under UITEST_SEARCH_DIRS; it is installed to
# /System/Library/Tools so gershwin-developer's "make test" can invoke it on a
# built desktop (see Library/Scripts/run-uitests.sh).
TOOL_NAME = uitest_tests

ADDITIONAL_CPPFLAGS += -I$(GNUSTEP_MAKEFILES)/TestFramework

ADDITIONAL_OBJCFLAGS += -Wno-deprecated
ADDITIONAL_OBJCCFLAGS += -Wno-deprecated

uitest_tests_OBJC_FILES=uitest_tests.m UITestStrayApps.m UITestDetachedLaunch.m UITestScriptLimit.m ../JUnitReporter.m
uitest_tests_C_FILES=UITestScreenHistory.c
uitest_tests_LIBRARIES = gnustep-gui gnustep-base objc
uitest_tests_CFLAGS += $(shell pkg-config --cflags xcb 2>/dev/null)
uitest_tests_TOOL_LIBS += $(shell pkg-config --libs xcb 2>/dev/null || echo -lxcb) -lpthread

include $(GNUSTEP_MAKEFILES)/tool.make

# t_junit - unit coverage for the JUnit result model and serializer.
# t_treeformat - unit coverage for the DriveUI widget tree wire format.
TEST_TOOL_NAME = t_junit t_treeformat t_strayapps t_driveuisocket t_detachedlaunch t_appoutput t_parser t_scriptlimit

t_junit_OBJC_FILES = t_junit.m ../JUnitReporter.m
t_junit_TOOL_LIBS = -lgnustep-base

t_treeformat_OBJC_FILES = t_treeformat.m
t_treeformat_TOOL_LIBS = -lgnustep-base

t_strayapps_OBJC_FILES = t_strayapps.m
t_strayapps_TOOL_LIBS = -lgnustep-base

t_driveuisocket_OBJC_FILES = t_driveuisocket.m
t_driveuisocket_TOOL_LIBS = -lgnustep-base

t_detachedlaunch_OBJC_FILES = t_detachedlaunch.m
t_detachedlaunch_TOOL_LIBS = -lgnustep-base

t_appoutput_OBJC_FILES = t_appoutput.m
t_appoutput_TOOL_LIBS = -lgnustep-base

t_parser_OBJC_FILES = t_parser.m
t_parser_TOOL_LIBS = -lgnustep-base

t_scriptlimit_OBJC_FILES = t_scriptlimit.m
t_scriptlimit_TOOL_LIBS = -lgnustep-base

include $(GNUSTEP_MAKEFILES)/test-tool.make

PREFIX ?= /
BINDIR ?= $(GNUSTEP_SYSTEM_TOOLS)
ifeq ($(BINDIR),)
BINDIR := /System/Library/Tools
endif

after-install::
	mkdir -p $(DESTDIR)$(BINDIR)
	install -m 0755 obj/uitest_tests $(DESTDIR)$(BINDIR)/uitest_tests

after-uninstall::
	rm -f $(DESTDIR)$(BINDIR)/uitest_tests

after-clean::
	rm -f core core.* *.core \
	test_*.out test_*.err \
	tests.log tests.sum oldtests.log oldtests.sum

