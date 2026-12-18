#include "config.h"

#include <assert.h>
#include <stdio.h>
#include <string.h>

static void expect_ascii(const CHAR16 *actual, const char *expected)
{
    while (*expected) {
        assert(*actual == (UINT8)*expected);
        ++actual;
        ++expected;
    }
    assert(*actual == 0);
}

static void test_valid_entries_and_whitespace(void)
{
    const char input[] =
        "# comment\r\n"
        "  Dino Game  |  \\EFI\\EFI-gaming\\Games\\Dino.efi  \r\n"
        "\n"
        "Puzzle|\\EFI\\Games\\Puzzle.efi";
    GAME_ENTRY games[4];
    UINTN count = parse_game_config(input, sizeof(input) - 1, games, 4);

    assert(count == 2);
    expect_ascii(games[0].name, "Dino Game");
    expect_ascii(games[0].path, "\\EFI\\EFI-gaming\\Games\\Dino.efi");
    expect_ascii(games[1].name, "Puzzle");
}

static void test_invalid_lines_are_skipped(void)
{
    const char input[] =
        "missing separator\n"
        "|\\EFI\\empty-name.efi\n"
        "relative|Games\\bad.efi\n"
        "Valid|\\EFI\\valid.efi\n";
    GAME_ENTRY games[4];

    assert(parse_game_config(input, sizeof(input) - 1, games, 4) == 1);
    expect_ascii(games[0].name, "Valid");
}

static void test_non_ascii_is_rejected(void)
{
    const char input[] = "Bad\xC3\xA9|\\EFI\\bad.efi\nGood|\\EFI\\good.efi";
    GAME_ENTRY games[2];

    assert(parse_game_config(input, sizeof(input) - 1, games, 2) == 1);
    expect_ascii(games[0].name, "Good");
}

static void test_overlong_line_does_not_split_into_fake_entry(void)
{
    char input[400];
    memset(input, 'A', sizeof(input));
    const char *tail = "\nGood|\\EFI\\good.efi\n";
    memcpy(input + 280, tail, strlen(tail));
    GAME_ENTRY games[2];

    assert(parse_game_config(input, 302, games, 2) == 1);
    expect_ascii(games[0].name, "Good");
}

static void test_capacity_and_empty_input(void)
{
    const char input[] =
        "One|\\EFI\\one.efi\n"
        "Two|\\EFI\\two.efi\n";
    GAME_ENTRY games[1];

    assert(parse_game_config(input, sizeof(input) - 1, games, 1) == 1);
    assert(parse_game_config(0, 0, games, 1) == 0);
    assert(parse_game_config(input, sizeof(input) - 1, 0, 1) == 0);
    assert(parse_game_config(input, sizeof(input) - 1, games, 0) == 0);
}

int main(void)
{
    test_valid_entries_and_whitespace();
    test_invalid_lines_are_skipped();
    test_non_ascii_is_rejected();
    test_overlong_line_does_not_split_into_fake_entry();
    test_capacity_and_empty_input();
    puts("GameLoader config tests: PASS");
    return 0;
}
