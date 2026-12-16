#include <stdio.h>
#include <string.h>

#include "advp_enroll.h"

static int failures;
#define CHECK(cond, ...) do { if (!(cond)) { failures++; printf("FAIL line %d: ", __LINE__); printf(__VA_ARGS__); printf("\n"); } } while (0)

#define S(x) ((int64_t)(x) * 1000000)

static advp_peer_id_t peer(uint8_t n)
{
    advp_peer_id_t p = { .type = 0, .val = { n, 0x22, 0x33, 0x44, 0x55, 0x66 } };
    return p;
}

static advp_peer_t check(advp_enroll_t *e, const advp_peer_id_t *p, bool subscribed, int64_t now_us)
{
    advp_check_t r = advp_enroll_check_peer(e, p, subscribed, now_us);
    CHECK(r.dropped == false || r.peer == ADVP_PEER_ENROLLED, "only an enrolment drops a phone");
    return r.peer;
}

static void first_phone_enrolls_without_a_window(void)
{
    advp_enroll_t e = { 0 };
    advp_peer_id_t a = peer(1);
    CHECK(check(&e, &a, false, S(5)) == ADVP_PEER_STRANGER, "not subscribed yet: not enrolled");
    CHECK(e.count == 0, "count stays 0, got %d", e.count);
    CHECK(check(&e, &a, true, S(5)) == ADVP_PEER_ENROLLED, "first phone enrolls once it subscribes");
    CHECK(e.count == 1, "count 1, got %d", e.count);
    CHECK(check(&e, &a, true, S(6)) == ADVP_PEER_PHONE, "the same phone is known on its next link");
    CHECK(check(&e, &a, false, S(7)) == ADVP_PEER_PHONE, "known before it subscribes again");
}

static void window_closed_refuses_a_second_phone(void)
{
    advp_enroll_t e = { 0 };
    advp_peer_id_t a = peer(1), b = peer(2);
    check(&e, &a, true, S(1));
    CHECK(check(&e, &b, true, S(2)) == ADVP_PEER_REFUSED, "second phone refused with no window");
    CHECK(check(&e, &b, false, S(2)) == ADVP_PEER_REFUSED, "refused before it subscribes too");
    CHECK(e.count == 1, "count stays 1, got %d", e.count);

    advp_peer_id_t a_other_type = a;
    a_other_type.type = 1;
    CHECK(check(&e, &a_other_type, true, S(3)) == ADVP_PEER_REFUSED, "address type is part of the id");
}

static void window_open_takes_one_phone(void)
{
    advp_enroll_t e = { 0 };
    advp_peer_id_t a = peer(1), b = peer(2), c = peer(3);
    check(&e, &a, true, S(1));
    CHECK(advp_enroll_open_window(&e, S(100), ADVP_ENROLL_DEFAULT_S) == 60, "opens for 60 s");
    CHECK(advp_enroll_window_left(&e, S(100)) == 60, "60 s left at once, got %u", advp_enroll_window_left(&e, S(100)));
    CHECK(advp_enroll_window_left(&e, S(100) + 500000) == 60, "rounded up: 59.5 s shows as 60");
    CHECK(check(&e, &b, false, S(110)) == ADVP_PEER_STRANGER, "not subscribed: window stays open");
    CHECK(advp_enroll_window_left(&e, S(110)) == 50, "50 s left, got %u", advp_enroll_window_left(&e, S(110)));
    CHECK(check(&e, &a, true, S(111)) == ADVP_PEER_PHONE, "a known phone does not use the window");
    CHECK(advp_enroll_window_left(&e, S(111)) == 49, "still open after the known phone");
    CHECK(check(&e, &b, true, S(159)) == ADVP_PEER_ENROLLED, "new phone enrolls inside the window");
    CHECK(e.count == 2, "count 2, got %d", e.count);
    CHECK(advp_enroll_window_left(&e, S(159)) == 0, "the window closes on that enrolment");
    CHECK(check(&e, &c, true, S(160)) == ADVP_PEER_REFUSED, "a third phone needs a new opening");
}

static void window_expires(void)
{
    advp_enroll_t e = { 0 };
    advp_peer_id_t a = peer(1), b = peer(2);
    check(&e, &a, true, S(1));
    advp_enroll_open_window(&e, S(10), 60);
    CHECK(advp_enroll_window_left(&e, S(70)) == 0, "closed at the deadline");
    CHECK(check(&e, &b, true, S(70)) == ADVP_PEER_REFUSED, "refused at the deadline");
    CHECK(check(&e, &b, true, S(70) - 1) == ADVP_PEER_ENROLLED, "accepted just before it");
}

static void window_limits(void)
{
    advp_enroll_t e = { 0 };
    CHECK(advp_enroll_open_window(&e, S(0), 500) == ADVP_ENROLL_MAX_S, "clamped to %d s", ADVP_ENROLL_MAX_S);
    CHECK(advp_enroll_window_left(&e, S(0)) == ADVP_ENROLL_MAX_S, "120 s left");
    CHECK(advp_enroll_open_window(&e, S(5), 0) == 0, "0 closes");
    CHECK(advp_enroll_window_left(&e, S(5)) == 0, "closed");
    CHECK(advp_enroll_window_left(&e, S(-10)) == 0, "a closed window stays closed before its deadline too");
}

static void parse_seconds(void)
{
    static const struct { const char *text; bool ok; unsigned seconds; } cases[] = {
        { "", true, ADVP_ENROLL_DEFAULT_S }, { "1", true, 1 }, { "30", true, 30 }, { "120", true, 120 },
        { "0", false, 0 }, { "121", false, 0 }, { "-5", false, 0 }, { "+5", false, 0 }, { " 5", false, 0 },
        { "5 ", false, 0 }, { "5s", false, 0 }, { "abc", false, 0 }, { "99999999999999999999", false, 0 },
    };
    for (size_t i = 0; i < sizeof(cases) / sizeof(cases[0]); i++) {
        unsigned seconds = 777;
        bool ok = advp_enroll_parse_seconds(cases[i].text, &seconds);
        CHECK(ok == cases[i].ok && (!ok || seconds == cases[i].seconds), "\"%s\": got %d/%u", cases[i].text, ok, seconds);
    }
}

static void full_list_rolls_over(void)
{
    advp_enroll_t e = { 0 };
    for (uint8_t n = 1; n <= ADVP_PHONES_MAX + 1; n++) {
        advp_peer_id_t p = peer(n), first = peer(1);
        if (n > 1) advp_enroll_open_window(&e, S(n * 100), 60);
        advp_check_t r = advp_enroll_check_peer(&e, &p, true, S(n * 100 + 1));
        CHECK(r.peer == ADVP_PEER_ENROLLED, "phone %u enrolls", n);
        CHECK(r.dropped == (n == ADVP_PHONES_MAX + 1), "phone %u: only the fifth drops one", n);
        if (r.dropped) CHECK(memcmp(&r.dropped_id, &first, sizeof(first)) == 0, "the dropped one is phone 1");
    }
    CHECK(e.count == ADVP_PHONES_MAX, "count stays at %d, got %d", ADVP_PHONES_MAX, e.count);
    for (int i = 0; i < e.count; i++) {
        advp_peer_id_t want = peer((uint8_t)(i + 2));
        CHECK(memcmp(&e.phones[i], &want, sizeof(want)) == 0, "slot %d holds phone %d, oldest first", i, i + 2);
    }
    advp_peer_id_t first = peer(1), last = peer(ADVP_PHONES_MAX + 1);
    CHECK(check(&e, &first, true, S(1000)) == ADVP_PEER_REFUSED, "the oldest phone was dropped");
    CHECK(check(&e, &last, true, S(1000)) == ADVP_PEER_PHONE, "the newest is kept");
}

static advp_enroll_t four_phones(void)
{
    advp_enroll_t e = { 0 };
    for (uint8_t n = 1; n <= ADVP_PHONES_MAX; n++) {
        advp_peer_id_t p = peer(n);
        if (n > 1) advp_enroll_open_window(&e, S(n * 100), 60);
        advp_enroll_check_peer(&e, &p, true, S(n * 100 + 1));
    }
    return e;
}

static bool drops(const advp_enroll_t *e, const advp_peer_id_t *bonded, int n, uint8_t writer, int64_t now_us,
                  advp_peer_id_t *drop)
{
    advp_peer_id_t w = peer(writer);
    return advp_enroll_bond_to_drop(e, bonded, n, &w, now_us, drop);
}

static void a_full_bond_store_spares_strangers_first(void)
{
    advp_enroll_t e = four_phones();
    advp_peer_id_t got, stranger = peer(9);
    /* The store's order is not the list's: phone 1 paired again (REPEAT_PAIRING) and moved to the end. */
    advp_peer_id_t bonded[] = { peer(2), stranger, peer(3), peer(1) };
    CHECK(drops(&e, bonded, 4, 5, S(1000), &got) && memcmp(&got, &stranger, sizeof(got)) == 0,
          "a stranger's bond goes first, window closed");
    advp_enroll_open_window(&e, S(1000), 60);
    CHECK(drops(&e, bonded, 4, 5, S(1001), &got) && memcmp(&got, &stranger, sizeof(got)) == 0,
          "a stranger's bond goes first, window open");
    CHECK(drops(&e, bonded, 4, 9, S(1001), &got) && memcmp(&got, &stranger, sizeof(got)) != 0,
          "never the writer's own bond");
}

static void a_full_bond_store_drops_the_phone_the_enrolment_drops(void)
{
    advp_enroll_t e = four_phones();
    advp_peer_id_t got, first = peer(1);
    advp_peer_id_t bonded[] = { peer(2), peer(3), peer(4), peer(1) };
    CHECK(!drops(&e, bonded, 4, 5, S(1000), &got), "window closed: a new central gets no room");
    CHECK(!drops(&e, bonded, 4, 2, S(1000), &got), "an enrolled phone never pushes out another");
    advp_enroll_open_window(&e, S(1000), 60);
    CHECK(drops(&e, bonded, 4, 5, S(1001), &got) && memcmp(&got, &first, sizeof(got)) == 0,
          "window open: the list's oldest (phone 1), not the store's oldest (phone 2)");
    CHECK(!drops(&e, bonded, 4, 3, S(1001), &got), "window open, enrolled writer: still nothing");

    advp_peer_id_t fifth = peer(5);
    advp_check_t r = advp_enroll_check_peer(&e, &fifth, true, S(1002));
    CHECK(r.dropped && memcmp(&r.dropped_id, &first, sizeof(first)) == 0, "and its enrolment drops that same phone");

    advp_peer_id_t no_first[] = { peer(2), peer(3), peer(4) };
    advp_enroll_t f = four_phones();
    advp_enroll_open_window(&f, S(1000), 60);
    advp_peer_id_t second = peer(2);
    CHECK(drops(&f, no_first, 3, 5, S(1001), &got) && memcmp(&got, &second, sizeof(got)) == 0,
          "the oldest phone that still has a bond");
}

static void enrolment_is_possible_with_no_phone_or_an_open_window(void)
{
    advp_enroll_t e = { 0 };
    advp_peer_id_t a = peer(1);
    CHECK(advp_enroll_possible(&e, S(1)), "no phone yet");
    advp_enroll_check_peer(&e, &a, true, S(1));
    CHECK(!advp_enroll_possible(&e, S(2)), "one phone, window closed");
    advp_enroll_open_window(&e, S(2), 10);
    CHECK(advp_enroll_possible(&e, S(11)), "window open");
    CHECK(!advp_enroll_possible(&e, S(12)), "window over");
}

int main(void)
{
    _Static_assert(sizeof(advp_peer_id_t) == 7, "same layout as NimBLE's ble_addr_t");
    first_phone_enrolls_without_a_window();
    window_closed_refuses_a_second_phone();
    window_open_takes_one_phone();
    window_expires();
    window_limits();
    parse_seconds();
    full_list_rolls_over();
    a_full_bond_store_spares_strangers_first();
    a_full_bond_store_drops_the_phone_the_enrolment_drops();
    enrolment_is_possible_with_no_phone_or_an_open_window();
    printf(failures ? "enroll: %d failure(s)\n" : "enroll: all cases pass\n", failures);
    return failures != 0;
}
