/*
 * mouse-zurdo: invierte clic izquierdo/derecho del Logitech M190 en Android sin root.
 * Captura el receptor con EVIOCGRAB y reemite los eventos por un mouse uinput.
 * Debe correr como uid shell (adb). Al morir el proceso, el kernel libera la captura.
 */
#include <errno.h>
#include <fcntl.h>
#include <linux/input.h>
#include <linux/uinput.h>
#include <poll.h>
#include <signal.h>
#include <stdio.h>
#include <string.h>
#include <sys/inotify.h>
#include <sys/ioctl.h>
#include <unistd.h>

#define VENDOR 0x046d
#define PRODUCT 0xc542
#define LONG_BITS (8 * sizeof(unsigned long))
#define NLONGS(n) (((n) + LONG_BITS - 1) / LONG_BITS)

static volatile sig_atomic_t running = 1;

static void on_signal(int sig) {
  (void)sig;
  running = 0;
}

static int has_bit(const unsigned long *bits, int n) {
  return (bits[n / LONG_BITS] >> (n % LONG_BITS)) & 1;
}

/* Función pura: intercambia izquierdo y derecho; el resto queda igual. */
static int swap_button(int code) {
  return code == BTN_LEFT ? BTN_RIGHT : code == BTN_RIGHT ? BTN_LEFT : code;
}

/* Abre el nodo del M190 (por vendor/product y capacidades de mouse) o devuelve -1. */
static int open_mouse(void) {
  for (int i = 0; i < 64; i++) {
    char path[32];
    snprintf(path, sizeof path, "/dev/input/event%d", i);
    int fd = open(path, O_RDONLY | O_CLOEXEC);
    if (fd < 0) continue;
    struct input_id id = {0};
    unsigned long keys[NLONGS(KEY_CNT)] = {0}, rels[NLONGS(REL_CNT)] = {0};
    if (ioctl(fd, EVIOCGID, &id) >= 0 && id.vendor == VENDOR && id.product == PRODUCT &&
        ioctl(fd, EVIOCGBIT(EV_KEY, sizeof keys), keys) >= 0 &&
        ioctl(fd, EVIOCGBIT(EV_REL, sizeof rels), rels) >= 0 &&
        has_bit(keys, BTN_LEFT) && has_bit(rels, REL_X)) {
      return fd;
    }
    close(fd);
  }
  return -1;
}

/* Crea el mouse virtual con las mismas teclas y ejes que el físico. */
static int create_virtual(int src) {
  int fd = open("/dev/uinput", O_WRONLY | O_CLOEXEC);
  if (fd < 0) return -1;
  unsigned long keys[NLONGS(KEY_CNT)] = {0}, rels[NLONGS(REL_CNT)] = {0};
  struct uinput_setup setup = {0};
  setup.id.bustype = BUS_VIRTUAL;
  setup.id.vendor = 0x0001;
  setup.id.product = 0x0190;
  setup.id.version = 1;
  snprintf(setup.name, sizeof setup.name, "M190 zurdo (virtual)");
  if (ioctl(src, EVIOCGBIT(EV_KEY, sizeof keys), keys) < 0 ||
      ioctl(src, EVIOCGBIT(EV_REL, sizeof rels), rels) < 0 ||
      ioctl(fd, UI_SET_EVBIT, EV_KEY) < 0 || ioctl(fd, UI_SET_EVBIT, EV_REL) < 0)
    goto fail;
  for (int i = 0; i < KEY_CNT; i++)
    if (has_bit(keys, i)) ioctl(fd, UI_SET_KEYBIT, i);
  for (int i = 0; i < REL_CNT; i++)
    if (has_bit(rels, i)) ioctl(fd, UI_SET_RELBIT, i);
  if (ioctl(fd, UI_DEV_SETUP, &setup) < 0 || ioctl(fd, UI_DEV_CREATE) < 0) goto fail;
  return fd;
fail:
  close(fd);
  return -1;
}

/* Espera a que no haya botones pulsados, para no dejar un clic "pegado" al capturar. */
static void wait_released(int fd) {
  while (running) {
    unsigned long keys[NLONGS(KEY_CNT)] = {0};
    if (ioctl(fd, EVIOCGKEY(sizeof keys), keys) < 0) return;
    int pressed = 0;
    for (size_t i = 0; i < NLONGS(KEY_CNT); i++) pressed |= keys[i] != 0;
    if (!pressed) return;
    usleep(50000);
  }
}

/* Reemite eventos hasta que el mouse se desconecta o llega una señal. */
static void forward(int src, int dst) {
  struct input_event ev;
  while (running) {
    ssize_t n = read(src, &ev, sizeof ev);
    if (n < 0 && errno == EINTR) continue;
    if (n != (ssize_t)sizeof ev) return;
    if (ev.type != EV_KEY && ev.type != EV_REL && ev.type != EV_SYN) continue;
    if (ev.type == EV_KEY) ev.code = swap_button(ev.code);
    if (write(dst, &ev, sizeof ev) < 0) return;
  }
}

/* Espera un cambio en /dev/input (conexión del mouse) o, como máximo, 1 s. */
static void wait_hotplug(int ino) {
  char buf[4096];
  struct pollfd pfd = {.fd = ino, .events = POLLIN};
  if (ino < 0) {
    sleep(1);
  } else if (poll(&pfd, 1, 1000) > 0 && read(ino, buf, sizeof buf) < 0) {
    usleep(200000);
  }
}

static int selftest(void) {
  int ok = swap_button(BTN_LEFT) == BTN_RIGHT && swap_button(BTN_RIGHT) == BTN_LEFT &&
           swap_button(BTN_MIDDLE) == BTN_MIDDLE && swap_button(BTN_SIDE) == BTN_SIDE;
  puts(ok ? "selftest ok" : "selftest FALLO");
  return !ok;
}

int main(int argc, char **argv) {
  if (argc > 1 && strcmp(argv[1], "--selftest") == 0) return selftest();
  setvbuf(stdout, NULL, _IOLBF, 0);
  struct sigaction sa = {0};
  sa.sa_handler = on_signal; /* sin SA_RESTART: read() se interrumpe */
  sigaction(SIGTERM, &sa, NULL);
  sigaction(SIGINT, &sa, NULL);
  signal(SIGHUP, SIG_IGN);

  /* IN_ATTRIB: ueventd ajusta los permisos justo después de crear el nodo. */
  int ino = inotify_init1(IN_CLOEXEC | IN_NONBLOCK);
  if (ino >= 0 && inotify_add_watch(ino, "/dev/input", IN_CREATE | IN_ATTRIB) < 0) {
    close(ino);
    ino = -1;
  }

  int busy = 0; /* ya avisado de que otra app retiene el mouse */
  while (running) {
    int src = open_mouse();
    if (src >= 0) {
      wait_released(src);
      /* Capturar primero: gana la carrera a otros mapeadores (p. ej. K2er). */
      if (ioctl(src, EVIOCGRAB, 1) < 0) {
        if (errno != EBUSY) {
          perror("EVIOCGRAB");
        } else if (!busy) {
          puts("ocupado: otra app (¿K2er?) retiene el mouse; reintentando");
          busy = 1;
        }
      } else {
        int dst = create_virtual(src);
        if (dst < 0) {
          perror("uinput");
        } else {
          busy = 0;
          puts("clic invertido: activo");
          forward(src, dst);
          ioctl(dst, UI_DEV_DESTROY);
          close(dst);
          puts("mouse liberado");
        }
      }
      close(src);
    }
    if (running) wait_hotplug(ino);
  }
  return 0;
}
