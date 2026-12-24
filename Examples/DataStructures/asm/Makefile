# Linked list + hash map written entirely in assembly (no C, no malloc).
#   make demo_x64     x86-64 NASM    (Linux, macOS Intel, Windows x64 via MSYS2)
#   make demo_arm64   ARM64 GNU as   (Linux ARM64, macOS Apple Silicon, Windows ARM64 via MSYS2 CLANGARM64)
#   make clean
# Windows with Visual Studio instead of MinGW: use .\quickBuild.ps1 (x64).
# Cross build from x86 Linux: make demo_arm64 CC=aarch64-linux-gnu-gcc, run with
#   qemu-aarch64 -L /usr/aarch64-linux-gnu ./demo_arm64
# Only the template's io library (printing) and driver.c are C/library code; the data structures are not.

# The template folder (override with: make T=/path/to/ASM_Template, or set ASM_TEMPLATE_HOME)
T ?= $(if $(ASM_TEMPLATE_HOME),$(ASM_TEMPLATE_HOME),$(abspath ../../..))

UNAME := $(shell uname -s)
ifeq ($(UNAME),Linux)
  EXE =
  FMT = elf64
  NASMFLAGS = -g -F dwarf
  IOFLAGS = -d ELF_TYPE
  XLIB = $(T)/64_Bit_Intel
  XDRIVER = $(XLIB)/driver.c
  AIO = $(T)/64_Bit_ARM/io.s
  ADRIVER = $(T)/64_Bit_ARM/driver.c
  LDFLAGS = -z noexecstack
else ifeq ($(UNAME),Darwin)
  EXE =
  FMT = macho64
  NASMFLAGS =
  IOFLAGS =
  XLIB = $(T)/M1_Mac
  XDRIVER = $(XLIB)/driver_intel.c
  AIO = $(T)/M1_Mac/io_arm.s
  ADRIVER = $(T)/M1_Mac/driver_arm.c
  LDFLAGS =
  XCC = clang -target x86_64-apple-macos13.0   # Intel build, runs through Rosetta 2 on Apple Silicon
  ACC = clang -arch arm64
else
  EXE = .exe
  FMT = win64
  NASMFLAGS =
  IOFLAGS =
  XLIB = $(T)/64_Bit_Windows
  XDRIVER = $(XLIB)/driver.c
  AIO = $(T)/64_Bit_Windows_ARM/io_c_fallback.c
  ADRIVER = $(T)/64_Bit_Windows_ARM/driver.c
  LDFLAGS =
endif
XCC ?= $(CC)
ACC ?= $(CC)

.PHONY: all clean
all: demo_x64$(EXE)

xio.o: $(XLIB)/io.asm
	nasm -f $(FMT) $(IOFLAGS) $< -o $@

demo_x64$(EXE): demo_x64.asm ds_x64.asm platform.inc xio.o
	nasm -f $(FMT) $(NASMFLAGS) -I$(XLIB)/ -I. demo_x64.asm -o demo_x64.o
	nasm -f $(FMT) $(NASMFLAGS) ds_x64.asm -o ds_x64.o
	$(XCC) $(LDFLAGS) -o $@ demo_x64.o ds_x64.o xio.o $(XDRIVER)

aio.o: $(AIO)
	$(ACC) -c $< -o $@

demo_arm64$(EXE): demo_arm64.S ds_arm64.S platform.h aio.o
	$(ACC) -g -c demo_arm64.S -o demo_arm64.o
	$(ACC) -g -c ds_arm64.S -o ds_arm64.o
	$(ACC) $(LDFLAGS) -o $@ demo_arm64.o ds_arm64.o aio.o $(ADRIVER)

clean:
	rm -f demo_x64 demo_arm64 *.exe *.o
