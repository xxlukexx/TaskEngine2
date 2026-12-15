// Reproduce the macOS GStreamer callback deadlock outside MATLAB and PTB.
// Run as a standalone process. A hung process must be sampled and stopped.
// See docs/native-development.md for the build command and expected stacks.

#include <gst/gst.h>
#include <stdio.h>
#include <string.h>

static void wait_for_state(GstElement *player, GstState state)
{
    GstState current = GST_STATE_VOID_PENDING;
    GstStateChangeReturn result =
        gst_element_get_state(player, &current, NULL, 2 * GST_SECOND);
    if (result != GST_STATE_CHANGE_SUCCESS || current != state)
        g_error("Did not reach %s", gst_element_state_get_name(state));
}

static void change_state(GstElement *player, GstState state)
{
    if (gst_element_set_state(player, state) == GST_STATE_CHANGE_FAILURE)
        g_error("Could not request %s", gst_element_state_get_name(state));
    wait_for_state(player, state);
}

int main(int argc, char **argv)
{
    gst_init(&argc, &argv);
    if (argc != 4 || (strcmp(argv[2], "seek") && strcmp(argv[2], "close"))) {
        fprintf(stderr, "Usage: %s /absolute/path/to/file.wav seek|close cycles\n", argv[0]);
        return 2;
    }
    guint64 cycles;
    if (!g_ascii_string_to_unsigned(argv[3], 10, 1, G_MAXINT, &cycles, NULL))
        g_error("Expected a positive cycle count");
    gchar *uri = g_filename_to_uri(argv[1], NULL, NULL);
    if (!uri || !g_file_test(argv[1], G_FILE_TEST_IS_REGULAR))
        g_error("Expected an absolute path to a WAV file");

    // As in silent TE playback, keep the hardware sink and mute the stream.
    GstElement *player = gst_element_factory_make("playbin", NULL);
    if (!player)
        g_error("Missing GStreamer playbin");
    g_object_set(player, "uri", uri, "volume", 0.0, "mute", TRUE, NULL);
    g_free(uri);
    setvbuf(stdout, NULL, _IOLBF, 0);
    g_print("%s, %s, %s\n", gst_version_string(), argv[2], argv[1]);
    change_state(player, GST_STATE_PAUSED);
    change_state(player, GST_STATE_PLAYING);

    // Sweep the delay relative to CoreAudio's independent callback clock.
    // These intervals stress the race. They do not model a trial schedule.
    gboolean seek = !strcmp(argv[2], "seek");
    for (guint64 i = 1; i <= cycles; i++) {
        if ((i - 1) % 50 == 0)
            g_print("%" G_GUINT64_FORMAT "/%" G_GUINT64_FORMAT "\n", i, cycles);
        if (seek) {
            g_usleep((i * 37) % 2400);
            if (!gst_element_seek_simple(player, GST_FORMAT_TIME,
                    GST_SEEK_FLAG_FLUSH | GST_SEEK_FLAG_ACCURATE, 0))
                g_error("Seek failed");
            wait_for_state(player, GST_STATE_PLAYING);
        } else {
            g_usleep(24000 + (i * 157) % 11500);
            change_state(player, GST_STATE_NULL);
            change_state(player, GST_STATE_PAUSED);
        }
        change_state(player, GST_STATE_PLAYING);
        gint64 position;
        if (!gst_element_query_position(player, GST_FORMAT_TIME, &position))
            g_error("Position query failed");
    }
    change_state(player, GST_STATE_NULL);
    gst_object_unref(player);
    g_print("Completed %" G_GUINT64_FORMAT " cycles\n", cycles);
    return 0;
}
