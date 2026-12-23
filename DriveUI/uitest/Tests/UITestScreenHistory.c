/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#include "UITestScreenHistory.h"

#include <pthread.h>
#include <stdlib.h>
#include <string.h>
#include <sys/time.h>
#include <time.h>
#include <xcb/xcb.h>

#define MAX_LINES 400
#define LINE_LENGTH 160
#define MAX_WINDOWS 1024

typedef struct
{
  xcb_window_t window;
  uint16_t width, height;
} WindowSize;

typedef struct
{
  xcb_connection_t *connection;
  xcb_window_t root;
  xcb_atom_t workarea, strut;
} Session;

/* The lines are shared by the watching thread and the harness. */
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static char lines[MAX_LINES][LINE_LENGTH];
static unsigned long lineCount;

/* Only used by the watching thread. */
static Session watching;
static WindowSize sizes[MAX_WINDOWS];
static unsigned int sizeCount;

static void
addLine(const char *text)
{
  struct timeval now;
  struct tm local;
  time_t seconds;
  char clock[16];

  gettimeofday(&now, NULL);
  seconds = now.tv_sec;
  localtime_r(&seconds, &local);
  strftime(clock, sizeof(clock), "%H:%M:%S", &local);

  pthread_mutex_lock(&lock);
  snprintf(lines[lineCount % MAX_LINES], LINE_LENGTH, "%s.%03d %s", clock,
    (int)(now.tv_usec / 1000), text);
  lineCount++;
  pthread_mutex_unlock(&lock);
}

static xcb_atom_t
atomNamed(xcb_connection_t *connection, const char *name)
{
  xcb_intern_atom_reply_t *reply = xcb_intern_atom_reply(connection,
    xcb_intern_atom(connection, 0, strlen(name), name), NULL);
  xcb_atom_t atom = (reply != NULL) ? reply->atom : XCB_ATOM_NONE;

  free(reply);
  return atom;
}

static int
openSession(Session *session)
{
  int number = 0;
  xcb_screen_iterator_t screens;

  session->connection = xcb_connect(NULL, &number);
  if (xcb_connection_has_error(session->connection))
    {
      xcb_disconnect(session->connection);
      return -1;
    }
  screens = xcb_setup_roots_iterator(xcb_get_setup(session->connection));
  while (number-- > 0 && screens.rem > 1)
    {
      xcb_screen_next(&screens);
    }
  session->root = screens.data->root;
  session->workarea = atomNamed(session->connection, "_NET_WORKAREA");
  session->strut = atomNamed(session->connection, "_NET_WM_STRUT_PARTIAL");
  return 0;
}

/* The first four numbers of a property as "a b c d"; 0 when it is not set. */
static int
fourNumbers(Session *session, xcb_window_t window, xcb_atom_t property,
  char *text, size_t length)
{
  xcb_get_property_reply_t *reply = xcb_get_property_reply(
    session->connection, xcb_get_property(session->connection, 0, window,
      property, XCB_ATOM_CARDINAL, 0, 4), NULL);
  int found = (reply != NULL && reply->format == 32
    && xcb_get_property_value_length(reply) >= 16);

  if (found)
    {
      const uint32_t *v = xcb_get_property_value(reply);

      snprintf(text, length, "%u %u %u %u", v[0], v[1], v[2], v[3]);
    }
  free(reply);
  return found;
}

static void
windowName(Session *session, xcb_window_t window, char *text, size_t length)
{
  xcb_get_property_reply_t *reply = xcb_get_property_reply(
    session->connection, xcb_get_property(session->connection, 0, window,
      XCB_ATOM_WM_NAME, XCB_GET_PROPERTY_TYPE_ANY, 0, 10), NULL);
  int bytes = (reply != NULL && reply->format == 8)
    ? xcb_get_property_value_length(reply) : 0;

  snprintf(text, length, "%.*s", bytes,
    bytes > 0 ? (const char *)xcb_get_property_value(reply) : "");
  free(reply);
}

static void
noteWorkArea(void)
{
  char numbers[64] = "not set";
  char text[LINE_LENGTH];

  fourNumbers(&watching, watching.root, watching.workarea, numbers,
    sizeof(numbers));
  snprintf(text, sizeof(text), "usable area (x y width height): %s", numbers);
  addLine(text);
}

static void
noteStrut(xcb_window_t window)
{
  char numbers[64] = "nothing";
  char name[48];
  char text[LINE_LENGTH];

  fourNumbers(&watching, window, watching.strut, numbers, sizeof(numbers));
  windowName(&watching, window, name, sizeof(name));
  snprintf(text, sizeof(text),
    "0x%x \"%s\" reserves (left right top bottom): %s", window, name, numbers);
  addLine(text);
}

/* Moving a window reports a new position many times a second, so only a new
 * size makes a line; the line has the position too. */
static void
noteConfigure(const xcb_configure_notify_event_t *event)
{
  char name[48];
  char text[LINE_LENGTH];
  unsigned int i;

  for (i = 0; i < sizeCount && sizes[i].window != event->window; i++)
    ;
  if (i == sizeCount)
    {
      if (sizeCount == MAX_WINDOWS)
        {
          return;
        }
      sizes[sizeCount].window = event->window;
      sizeCount++;
    }
  else if (sizes[i].width == event->width && sizes[i].height == event->height)
    {
      return;
    }
  sizes[i].width = event->width;
  sizes[i].height = event->height;

  windowName(&watching, event->window, name, sizeof(name));
  snprintf(text, sizeof(text), "0x%x \"%s\" is %ux%u%+d%+d", event->window,
    name, event->width, event->height, event->x, event->y);
  addLine(text);
}

static void
forgetWindow(xcb_window_t window)
{
  unsigned int i;

  for (i = 0; i < sizeCount; i++)
    {
      if (sizes[i].window == window)
        {
          sizes[i] = sizes[--sizeCount];
          return;
        }
    }
}

static void
watchProperties(xcb_window_t window)
{
  const uint32_t mask = XCB_EVENT_MASK_PROPERTY_CHANGE;

  xcb_change_window_attributes(watching.connection, window, XCB_CW_EVENT_MASK,
    &mask);
}

static void *
watchScreen(void *unused)
{
  xcb_generic_event_t *event;

  (void)unused;
  /* Errors, as for a window that is gone already, arrive here as events of
   * type 0 and are passed over. */
  while ((event = xcb_wait_for_event(watching.connection)) != NULL)
    {
      switch (event->response_type & 0x7f)
        {
          case XCB_CREATE_NOTIFY:
            watchProperties(((xcb_create_notify_event_t *)event)->window);
            break;
          case XCB_DESTROY_NOTIFY:
            forgetWindow(((xcb_destroy_notify_event_t *)event)->window);
            break;
          case XCB_CONFIGURE_NOTIFY:
            noteConfigure((xcb_configure_notify_event_t *)event);
            break;
          case XCB_PROPERTY_NOTIFY:
            {
              xcb_property_notify_event_t *e
                = (xcb_property_notify_event_t *)event;

              if (e->window == watching.root && e->atom == watching.workarea)
                {
                  noteWorkArea();
                }
              else if (e->window != watching.root
                && e->atom == watching.strut)
                {
                  noteStrut(e->window);
                }
            }
            break;
          default:
            break;
        }
      free(event);
      xcb_flush(watching.connection);
    }
  return NULL;
}

int
UITestScreenHistoryStart(void)
{
  const uint32_t mask = XCB_EVENT_MASK_PROPERTY_CHANGE
    | XCB_EVENT_MASK_SUBSTRUCTURE_NOTIFY;
  xcb_query_tree_reply_t *tree;
  pthread_t thread;
  int i;

  if (openSession(&watching) != 0)
    {
      return -1;
    }
  xcb_change_window_attributes(watching.connection, watching.root,
    XCB_CW_EVENT_MASK, &mask);
  tree = xcb_query_tree_reply(watching.connection,
    xcb_query_tree(watching.connection, watching.root), NULL);
  for (i = 0; tree != NULL && i < xcb_query_tree_children_length(tree); i++)
    {
      watchProperties(xcb_query_tree_children(tree)[i]);
    }
  free(tree);
  xcb_flush(watching.connection);

  if (pthread_create(&thread, NULL, watchScreen, NULL) != 0)
    {
      xcb_disconnect(watching.connection);
      return -1;
    }
  pthread_detach(thread);
  return 0;
}

void
UITestScreenHistoryMark(void)
{
  pthread_mutex_lock(&lock);
  lineCount = 0;
  pthread_mutex_unlock(&lock);
}

/* The space reserved by a window or, when the window manager framed it, by
 * the window inside. */
static void
reportStruts(Session *session, xcb_window_t parent, int depth, FILE *out)
{
  xcb_query_tree_reply_t *tree = xcb_query_tree_reply(session->connection,
    xcb_query_tree(session->connection, parent), NULL);
  int i;

  for (i = 0; tree != NULL && i < xcb_query_tree_children_length(tree); i++)
    {
      xcb_window_t window = xcb_query_tree_children(tree)[i];
      char numbers[64];
      char name[48];

      if (fourNumbers(session, window, session->strut, numbers,
          sizeof(numbers)))
        {
          windowName(session, window, name, sizeof(name));
          fprintf(out, "  now: 0x%x \"%s\" reserves (left right top bottom):"
            " %s\n", window, name, numbers);
        }
      if (depth > 1)
        {
          reportStruts(session, window, depth - 1, out);
        }
    }
  free(tree);
}

void
UITestScreenHistoryReport(FILE *out, const char *label)
{
  Session session;
  char numbers[64] = "not set";
  unsigned long i;

  fprintf(out, "[usable screen area and window sizes during %s]\n", label);
  pthread_mutex_lock(&lock);
  i = (lineCount > MAX_LINES) ? lineCount - MAX_LINES : 0;
  if (i > 0)
    {
      fprintf(out, "  (%lu earlier changes left out)\n", i);
    }
  for (; i < lineCount; i++)
    {
      fprintf(out, "  %s\n", lines[i % MAX_LINES]);
    }
  pthread_mutex_unlock(&lock);

  if (openSession(&session) != 0)
    {
      fprintf(out, "  now: no X display\n");
      return;
    }
  fourNumbers(&session, session.root, session.workarea, numbers,
    sizeof(numbers));
  fprintf(out, "  now: usable area (x y width height): %s\n", numbers);
  reportStruts(&session, session.root, 2, out);
  xcb_disconnect(session.connection);
}
