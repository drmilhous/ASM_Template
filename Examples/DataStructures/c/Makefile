# C list + hash map (ds.c), used from C and from assembly.
#   make test         build and run test_ds (plain C, any platform)
#   make demo_nasm    x86-64 assembly calling ds.c   (Linux, macOS Intel, Windows x64 via MSYS2)
#   make demo_gas     ARM64 assembly calling ds.c    (Linux ARM64, macOS Apple Silicon, Windows ARM64 via MSYS2 CLANGARM64)
#   make clean
# Windows with Visual Studio instead of MinGW: use .\quickBuild.ps1 (x64) or the C test with cl.
# Cross build from x86 Linux: make demo_gas CC=aarch64-linux-gnu-gcc, run with
#   qemu-aarch64 -L /usr/aarch64-linux-gnu ./demo_gas

# The template folder (override with: make T=/path/to/ASM_Template, or set ASM_TEMPLATE_HOME)
T ?= $(if $(ASM_TEMPLATE_HOME),$(ASM_TEMPLATE_HOME),$(abspath ../../..))

UNAME := $(shell uname -s)
ifeq ($(UNAME),Linux)
  CC ?= gcc
  EXE =
  FMT = elf64
  NASMFLAGS = -g -F dwarf
  IOFLAGS = -d ELF_TYPE
  XLIB = $(T)/64_Bit_Intel
  XDRIVER = $(XLIB)/driver.c
  ALIB = $(T)/64_Bit_ARM
  AIO = $(ALIB)/io.s
  ADRIVER = $(ALIB)/driver.c
  LDFLAGS = -z noexecstack
else ifeq ($(UNAME),Darwin)
  EXE =
  FMT = macho64
  NASMFLAGS =
  IOFLAGS =
  XLIB = $(T)/M1_Mac
  XDRIVER = $(XLIB)/driver_intel.c
  ALIB = $(T)/M1_Mac
  AIO = $(ALIB)/io_arm.s
  ADRIVER = $(ALIB)/driver_arm.c
  LDFLAGS =
  XCC = clang -target x86_64-apple-macos13.0   # Intel build, runs through Rosetta 2 on Apple Silicon
  ACC = clang -arch arm64
else
  CC ?= gcc
  EXE = .exe
  FMT = win64
  NASMFLAGS =
  IOFLAGS =
  XLIB = $(T)/64_Bit_Windows
  XDRIVER = $(XLIB)/driver.c
  ALIB = $(T)/64_Bit_Windows_ARM
  AIO = $(ALIB)/io_c_fallback.c
  ADRIVER = $(ALIB)/driver.c
  LDFLAGS =
endif
XCC ?= $(CC)
ACC ?= $(CC)

.PHONY: all test clean
all: test_ds$(EXE)

test_ds$(EXE): test_ds.c ds.c ds.h
	$(CC) -Wall -Wextra -O1 -o $@ test_ds.c ds.c

test: test_ds$(EXE)
	./test_ds$(EXE)

# x86-64 assembly calling the C library
xio.o: $(XLIB)/io.asm
	nasm -f $(FMT) $(IOFLAGS) $< -o $@

demo_nasm$(EXE): demo_nasm.asm platform.inc xio.o ds.c ds.h
	nasm -f $(FMT) $(NASMFLAGS) -I$(XLIB)/ -I. $< -o demo_nasm.o
	$(XCC) -O1 $(LDFLAGS) -o $@ demo_nasm.o xio.o ds.c $(XDRIVER)

# ARM64 assembly calling the C library
aio.o: $(AIO)
	$(ACC) -c $< -o $@

demo_gas$(EXE): demo_gas.S platform.h aio.o ds.c ds.h
	$(ACC) -g -c demo_gas.S -o demo_gas.o
	$(ACC) -O1 $(LDFLAGS) -o $@ demo_gas.o aio.o ds.c $(ADRIVER)

clean:
	rm -f test_ds demo_nasm demo_gas *.exe *.o
