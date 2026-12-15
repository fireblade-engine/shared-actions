#include <stdio.h>
#include <string.h>
int main(int argc, char **argv) {
  if (argc > 1 && strcmp(argv[1], "--help") == 0) { puts("usage: ftool [--help]"); return 0; }
  puts("ftool");
  return 0;
}
