// Exact solver for Triple Tile Tap boards (development tool, not part of the game).
//
// Reads boards exported by tools/export_boards.gd and, for each, reports:
//   - how many of the tiles free at the start can lead to a win
//   - along one winning line: at each step, how many free tiles still lead
//     to a win and how many lose for certain ("mistakes")
//
// Build:  gcc -O3 -march=native -o tools/solver tools/solver.c
// Input (per board):  "BOARD n candidate tiles cap"
//                     tiles types on one line
//                     one line per tile: count, then the tiles resting on it
// Output (per board): one line of numbers (see print at the bottom).
//
// Rules, same as the game: tap a free tile (nothing resting on it) and it goes
// to the tray; three of an animal clear; if the tray then holds `cap` tiles,
// the game is lost. The hand is just "tiles taken, per animal, modulo 3", so a
// position is fully described by which tiles have been taken.
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define MAXN 256
#define MAXT 64
#define WIN 1
#define LOSE 0
#define UNKNOWN 2

static int N, CAP, NT;
static int type_of[MAXN];
static int nabove[MAXN], above[MAXN][32];
static int nbelow[MAXN], below[MAXN][32];
static int block[MAXN];
static uint8_t taken[MAXN];
static int hand[MAXT], hand_size, left_n;
static uint64_t zob1[MAXN], zob2[MAXN], h1, h2;
static long nodes, budget;

// dead positions (proven lost), open addressing, stamped per board
#define TBITS 22
#define TSIZE (1u << TBITS)
static uint64_t tk1[TSIZE], tk2[TSIZE];
static uint32_t tstamp[TSIZE], stamp = 1;

static int dead_has(void) {
    uint32_t i = (uint32_t)h1 & (TSIZE - 1);
    while (tstamp[i] == stamp) {
        if (tk1[i] == h1 && tk2[i] == h2) return 1;
        i = (i + 1) & (TSIZE - 1);
    }
    return 0;
}
static void dead_add(void) {
    uint32_t i = (uint32_t)h1 & (TSIZE - 1);
    while (tstamp[i] == stamp) i = (i + 1) & (TSIZE - 1);
    tstamp[i] = stamp; tk1[i] = h1; tk2[i] = h2;
}

static uint64_t rng_state = 88172645463325252ull;
static uint64_t xr(void) { rng_state ^= rng_state << 13; rng_state ^= rng_state >> 7; rng_state ^= rng_state << 17; return rng_state; }

// returns 0 if this move makes the tray overflow (and leaves state unchanged)
static int take(int i) {
    int t = type_of[i];
    int after = hand_size + 1 - (hand[t] == 2 ? 3 : 0);
    if (after >= CAP) return 0;
    taken[i] = 1; left_n--;
    h1 ^= zob1[i]; h2 ^= zob2[i];
    for (int k = 0; k < nbelow[i]; k++) block[below[i][k]]--;
    if (hand[t] == 2) { hand[t] = 0; hand_size -= 2; } else { hand[t]++; hand_size++; }
    return 1;
}
static void untake(int i) {
    int t = type_of[i];
    if (hand[t] == 0) { hand[t] = 2; hand_size += 2; } else { hand[t]--; hand_size--; }
    for (int k = 0; k < nbelow[i]; k++) block[below[i][k]]++;
    h1 ^= zob1[i]; h2 ^= zob2[i];
    taken[i] = 0; left_n++;
}
static int free_tiles(int *out) {
    int m = 0;
    for (int i = 0; i < N; i++) if (!taken[i] && block[i] == 0) out[m++] = i;
    return m;
}

static int path[MAXN], path_len;

// Can the current position still be won? Records a winning line in `path`.
static int solve(int depth) {
    if (left_n == 0) { path_len = depth; return WIN; }
    if (dead_has()) return LOSE;
    if (++nodes > budget) return UNKNOWN;
    int fr[MAXN];
    int m = free_tiles(fr);
    // try finishing a match first, then animals already in the tray, then the rest
    // (an order only: every choice is still tried, so a "lose" is always proven)
    int order[MAXN], no = 0;
    for (int pass = 0; pass < 3; pass++)
        for (int k = 0; k < m; k++) {
            int h = hand[type_of[fr[k]]];
            if ((pass == 0 && h == 2) || (pass == 1 && h == 1) || (pass == 2 && h == 0)) order[no++] = fr[k];
        }
    int unknown = 0;
    for (int k = 0; k < no; k++) {
        int i = order[k];
        if (!take(i)) continue;
        path[depth] = i;
        int r = solve(depth + 1);
        untake(i);
        if (r == WIN) return WIN;
        if (r == UNKNOWN) unknown = 1;
    }
    if (unknown) return UNKNOWN;
    dead_add();
    return LOSE;
}

// is taking tile i from here winnable? (WIN / LOSE / UNKNOWN)
static int try_move(int i, long per_query) {
    if (!take(i)) return LOSE;  // tray overflows at once
    nodes = 0; budget = per_query;
    int saved[MAXN], sl = path_len;
    memcpy(saved, path, sizeof(int) * N);
    int r = solve(0);
    memcpy(path, saved, sizeof(int) * N); path_len = sl;
    untake(i);
    return r;
}

static void reset_position(void) {
    memset(taken, 0, sizeof(taken)); memset(hand, 0, sizeof(hand));
    hand_size = 0; left_n = N; h1 = h2 = 0;
    for (int i = 0; i < N; i++) block[i] = nabove[i];
}

typedef struct { int ok, first_free, first_win, decisions, mistakes, forced, unknown; long extra, losing; } Stats;

// Scores the current board: finds a winning line, then at every real decision
// on it (no match ready to finish, more than one free tile) counts the choices
// that still win and those that surely lose. Leaves the position reset.
static Stats evaluate(long per_query, int *line_out) {
    Stats st = {0};
    stamp++;
    reset_position();
    int fr[MAXN];
    st.first_free = free_tiles(fr);
    nodes = 0; budget = per_query * 20;
    if (solve(0) != WIN) return st;
    st.ok = 1;
    int len = path_len, line[MAXN];
    memcpy(line, path, sizeof(int) * len);
    if (line_out) memcpy(line_out, line, sizeof(int) * len);
    for (int s = 0; s < len; s++) {
        int f2[MAXN], m2 = free_tiles(f2), matchable = 0;
        for (int k = 0; k < m2; k++) if (hand[type_of[f2[k]]] == 2) matchable = 1;
        if (!matchable && m2 > 1) {
            int w = 0, l = 0;
            for (int k = 0; k < m2; k++) {
                int q = try_move(f2[k], per_query);
                if (q == WIN) w++; else if (q == LOSE) l++; else st.unknown++;
            }
            if (s == 0) st.first_win = w;
            st.decisions++;
            if (l > 0) st.mistakes++;
            if (w <= 1) st.forced++;
            st.extra += w > 0 ? w - 1 : 0;
            st.losing += l;
        }
        take(line[s]);
    }
    reset_position();
    return st;
}

// lower is harder: safe extra choices, then (as a tie-break) fewer losing picks
static long score(Stats s) { return s.ok ? s.extra * 1000 - s.losing : (1L << 40); }

static int read_board(int *level, int *cand) {
    char word[32];
    while (scanf("%31s", word) == 1) {
        if (strcmp(word, "BOARD")) continue;
        if (scanf("%d %d %d %d", level, cand, &N, &CAP) != 4) return 0;
        for (int i = 0; i < N; i++) if (scanf("%d", &type_of[i]) != 1) return 0;
        memset(nbelow, 0, sizeof(nbelow));
        for (int i = 0; i < N; i++) {
            if (scanf("%d", &nabove[i]) != 1) return 0;
            for (int k = 0; k < nabove[i]; k++) {
                int j;
                if (scanf("%d", &j) != 1) return 0;
                above[i][k] = j;
                below[j][nbelow[j]++] = i;
            }
        }
        return 1;
    }
    return 0;
}

// "opt" mode: improve each board by swapping the animals of two tiles at a
// time, keeping any swap that leaves the board winnable and no easier.
static void optimise(long per_query, int iters) {
    int level, cand;
    while (read_board(&level, &cand)) {
        int line[MAXN], best_line[MAXN];
        Stats cur = evaluate(per_query, line);
        Stats first = cur;
        memcpy(best_line, line, sizeof(int) * N);
        for (int it = 0; it < iters && cur.ok; it++) {
            int i = xr() % N, j = xr() % N;
            if (type_of[i] == type_of[j]) continue;
            int t = type_of[i]; type_of[i] = type_of[j]; type_of[j] = t;
            Stats nw = evaluate(per_query, line);
            if (nw.ok && nw.unknown == 0 && score(nw) <= score(cur)) {
                cur = nw;
                memcpy(best_line, line, sizeof(int) * N);
            } else {
                t = type_of[i]; type_of[i] = type_of[j]; type_of[j] = t;
            }
        }
        // RESULT level candidate ok decisions extra_before extra_after mistakes forced losing
        printf("RESULT %d %d %d %d %ld %ld %d %d %ld\n", level, cand, cur.ok, cur.decisions, first.extra, cur.extra,
               cur.mistakes, cur.forced, cur.losing);
        printf("TYPES"); for (int i = 0; i < N; i++) printf(" %d", type_of[i]); printf("\n");
        printf("ORDER"); for (int i = 0; i < N; i++) printf(" %d", best_line[i]); printf("\n");
        fflush(stdout);
    }
}

int main(int argc, char **argv) {
    long per_query = argc > 1 ? atol(argv[1]) : 200000;
    for (int i = 0; i < MAXN; i++) { zob1[i] = xr(); zob2[i] = xr(); }
    if (argc > 2 && !strcmp(argv[2], "opt")) {
        optimise(per_query, argc > 3 ? atoi(argv[3]) : 200);
        return 0;
    }
    char word[32];
    while (scanf("%31s", word) == 1) {
        if (strcmp(word, "BOARD")) continue;
        int level, cand;
        if (scanf("%d %d %d %d", &level, &cand, &N, &CAP) != 4) break;
        NT = 0;
        for (int i = 0; i < N; i++) { scanf("%d", &type_of[i]); if (type_of[i] + 1 > NT) NT = type_of[i] + 1; }
        memset(nbelow, 0, sizeof(nbelow));
        for (int i = 0; i < N; i++) {
            scanf("%d", &nabove[i]);
            for (int k = 0; k < nabove[i]; k++) {
                int j; scanf("%d", &j);
                above[i][k] = j;
                below[j][nbelow[j]++] = i;
            }
        }
        // fresh position
        stamp++;
        memset(taken, 0, sizeof(taken)); memset(hand, 0, sizeof(hand));
        hand_size = 0; left_n = N; h1 = h2 = 0;
        for (int i = 0; i < N; i++) block[i] = nabove[i];

        // 1) the first move
        int fr[MAXN], m = free_tiles(fr);
        int first_win = 0, first_lose = 0, first_unk = 0;
        for (int k = 0; k < m; k++) {
            int r = try_move(fr[k], per_query);
            if (r == WIN) first_win++; else if (r == LOSE) first_lose++; else first_unk++;
        }
        // 2) one winning line, and at each step how many choices win or lose
        nodes = 0; budget = per_query * 20;
        int r = solve(0);
        int steps = 0, choice_steps = 0, mistake_steps = 0, forced = 0, unk_moves = 0;
        long safe_extra = 0, losing_moves = 0;
        if (r == WIN) {
            int line[MAXN], len = path_len;
            memcpy(line, path, sizeof(int) * len);
            for (int s = 0; s < len; s++) {
                int f2[MAXN], m2 = free_tiles(f2);
                int matchable = 0;
                for (int k = 0; k < m2; k++) if (hand[type_of[f2[k]]] == 2) matchable = 1;
                if (!matchable && m2 > 1) {
                    // a real decision: count the choices that still win / surely lose
                    int w = 0, l = 0;
                    for (int k = 0; k < m2; k++) {
                        int q = try_move(f2[k], per_query);
                        if (q == WIN) w++; else if (q == LOSE) l++; else unk_moves++;
                    }
                    choice_steps++;
                    if (l > 0) mistake_steps++;
                    if (w <= 1) forced++;
                    safe_extra += w > 0 ? w - 1 : 0;
                    losing_moves += l;
                }
                steps++;
                take(line[s]);
            }
        }
        // level candidate solvable first_free first_win first_lose first_unknown
        // decisions decisions_with_a_losing_choice forced_decisions
        // extra_winning_choices losing_choices unknown_choices
        printf("%d %d %d %d %d %d %d %d %d %d %ld %ld %d\n", level, cand, r == WIN ? 1 : (r == LOSE ? 0 : 2),
               m, first_win, first_lose, first_unk, choice_steps, mistake_steps, forced, safe_extra, losing_moves, unk_moves);
        fflush(stdout);
    }
    return 0;
}
