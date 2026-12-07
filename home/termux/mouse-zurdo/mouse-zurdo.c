/*
 * mouse-zurdo: invierte clic izquierdo/derecho de los mouse físicos en Android sin
 * root. Captura los nodos con EVIOCGRAB y reemite todo por un único mouse uinput.
 * Debe correr como uid shell (adb). Al morir el proceso, el kernel libera la captura.
 *
 * Con un hub de por medio (dock JSAUX) aparecen varios receptores a la vez y cada uno
 * mueve el cursor: si se invierte sólo uno, la mitad de los clics sale al derecho. Por
 * eso se capturan TODOS los mouse físicos (vendor != 0 y bus != virtual), quedando
 * fuera los nodos uinput (scrcpy, teclados virtuales) y el mouse virtual propio.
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

#define MAX_EVENTS 256
#define MAX_SRC 8
#define LONG_BITS (8 * sizeof(unsigned long))
#define NLONGS(n) (((n) + LONG_BITS - 1) / LONG_BITS)
#define VKEYS (sizeof(unsigned long) * NLONGS(KEY_CNT))
#define VRELS (sizeof(unsigned long) * NLONGS(REL_CNT))
#define VMSC (sizeof(unsigned long) * NLONGS(MSC_CNT))

#define SRC_NAME "Mouse zurdo (virtual)"

struct source {
  int fd;
  char path[32];
};

struct caps {
  unsigned long keys[NLONGS(KEY_CNT)];
  unsigned long rels[NLONGS(REL_CNT)];
  unsigned long msc[NLONGS(MSC_CNT)];
};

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

/* Lee id, nombre y capacidades de un nodo abierto; 1 si se parece a un mouse. */
static int read_caps(int fd, struct input_id *id, char *name, size_t nlen,
                     unsigned long *keys, unsigned long *rels) {
  if (ioctl(fd, EVIOCGID, id) < 0) return 0;
  name[0] = '\0';
  ioctl(fd, EVIOCGNAME(nlen), name);
  if (ioctl(fd, EVIOCGBIT(EV_KEY, VKEYS), keys) < 0) return 0;
  if (ioctl(fd, EVIOCGBIT(EV_REL, VRELS), rels) < 0) return 0;
  return has_bit(keys, BTN_LEFT) && has_bit(keys, BTN_RIGHT) && has_bit(rels, REL_X);
}

/*
 * Mouse físico: capacidades de mouse, vendor real y bus distinto de virtual.
 * Así quedan fuera scrcpy/uinput (BUS_VIRTUAL) y nuestro propio mouse virtual.
 */
static int is_physical_mouse(int fd, struct input_id *id, char *name, size_t nlen,
                             unsigned long *keys, unsigned long *rels) {
  if (!read_caps(fd, id, name, nlen, keys, rels)) return 0;
  if (id->bustype == BUS_VIRTUAL || id->vendor == 0x0000) return 0;
  return strstr(name, SRC_NAME) == NULL;
}

/* Abre todos los mouse físicos presentes; devuelve cuántos (0..max). */
static int collect(struct source *list, int max) {
  int n = 0;
  for (int i = 0; i < MAX_EVENTS && n < max; i++) {
    char path[32];
    snprintf(path, sizeof path, "/dev/input/event%d", i);
    int already = 0;
    for (int j = 0; j < n; j++)
      if (strcmp(list[j].path, path) == 0) already = 1;
    if (already) continue;
    int fd = open(path, O_RDONLY | O_CLOEXEC | O_NONBLOCK);
    if (fd < 0) continue;
    struct input_id id = {0};
    char name[128];
    unsigned long keys[NLONGS(KEY_CNT)] = {0}, rels[NLONGS(REL_CNT)] = {0};
    if (!is_physical_mouse(fd, &id, name, sizeof name, keys, rels)) {
      close(fd);
      continue;
    }
    list[n].fd = fd;
    snprintf(list[n].path, sizeof list[n].path, "%s", path);
    n++;
  }
  return n;
}

/* Une las capacidades de todas las fuentes capturadas. */
static void union_caps(struct source *list, int n, struct caps *c) {
  memset(c, 0, sizeof *c);
  for (int i = 0; i < n; i++) {
    unsigned long keys[NLONGS(KEY_CNT)] = {0}, rels[NLONGS(REL_CNT)] = {0};
    unsigned long msc[NLONGS(MSC_CNT)] = {0};
    if (ioctl(list[i].fd, EVIOCGBIT(EV_KEY, VKEYS), keys) < 0) continue;
    if (ioctl(list[i].fd, EVIOCGBIT(EV_REL, VRELS), rels) < 0) continue;
    ioctl(list[i].fd, EVIOCGBIT(EV_MSC, VMSC), msc);
    for (size_t b = 0; b < NLONGS(KEY_CNT); b++) c->keys[b] |= keys[b];
    for (size_t b = 0; b < NLONGS(REL_CNT); b++) c->rels[b] |= rels[b];
    for (size_t b = 0; b < NLONGS(MSC_CNT); b++) c->msc[b] |= msc[b];
  }
}

/* Crea el mouse virtual con la unión de teclas, ejes y MSC de las fuentes. */
static int create_virtual(const struct caps *c) {
  int fd = open("/dev/uinput", O_WRONLY | O_CLOEXEC);
  if (fd < 0) return -1;
  struct uinput_setup setup = {0};
  setup.id.bustype = BUS_VIRTUAL;
  setup.id.vendor = 0x0001;
  setup.id.product = 0x0190;
  setup.id.version = 1;
  snprintf(setup.name, sizeof setup.name, "%s", SRC_NAME);
  if (ioctl(fd, UI_SET_EVBIT, EV_KEY) < 0 || ioctl(fd, UI_SET_EVBIT, EV_REL) < 0 ||
      ioctl(fd, UI_SET_EVBIT, EV_SYN) < 0)
    goto fail;
  /* MSC_SCAN lo miran algunos mapeadores (K2er, emuladores) para identificar teclas. */
  if (has_bit(c->msc, MSC_SCAN) &&
      (ioctl(fd, UI_SET_EVBIT, EV_MSC) < 0 || ioctl(fd, UI_SET_MSCBIT, MSC_SCAN) < 0))
    goto fail;
  for (int i = 0; i < KEY_CNT; i++)
    if (has_bit(c->keys, i) && ioctl(fd, UI_SET_KEYBIT, i) < 0) goto fail;
  for (int i = 0; i < REL_CNT; i++)
    if (has_bit(c->rels, i) && ioctl(fd, UI_SET_RELBIT, i) < 0) goto fail;
  if (ioctl(fd, UI_DEV_SETUP, &setup) < 0 || ioctl(fd, UI_DEV_CREATE) < 0) goto fail;
  return fd;
fail:
  close(fd);
  return -1;
}

/* Estado de botones del físico; 1 si alguno pulsado. */
static int any_pressed(int fd, unsigned long *keys) {
  memset(keys, 0, VKEYS);
  if (ioctl(fd, EVIOCGKEY(VKEYS), keys) < 0) return 0;
  for (size_t i = 0; i < NLONGS(KEY_CNT); i++)
    if (keys[i] != 0) return 1;
  return 0;
}

/* ¿Las dos listas son el mismo conjunto de nodos (por ruta)? */
static int same_sources(const struct source *a, int na, const struct source *b, int nb) {
  if (na != nb) return 0;
  for (int i = 0; i < na; i++)
    if (strcmp(a[i].path, b[i].path) != 0) return 0;
  return 1;
}

/* Espera a que no haya botones pulsados, para no dejar un clic "pegado" al capturar. */
static void wait_released(int fd) {
  unsigned long keys[NLONGS(KEY_CNT)];
  while (running && any_pressed(fd, keys)) usleep(50000);
}

/*
 * Suelta en el virtual todo botón que el físico dejó pulsado: si el clic empezó antes
 * de capturar, el "up" nunca llegaría y Android quedaría con el botón pegado.
 */
static void sync_pressed(int src, int dst) {
  unsigned long keys[NLONGS(KEY_CNT)];
  if (!any_pressed(src, keys)) return;
  for (int i = 0; i < KEY_CNT; i++) {
    if (!has_bit(keys, i)) continue;
    struct input_event ev = {.type = EV_KEY, .code = swap_button(i), .value = 1};
    if (write(dst, &ev, sizeof ev) < 0) return;
  }
  struct input_event syn = {.type = EV_SYN, .code = SYN_REPORT, .value = 0};
  if (write(dst, &syn, sizeof syn) < 0) return;
}

/* Reenvía un evento de una fuente al virtual; 0 si la fuente murió. */
static int relay(int src, int dst) {
  struct input_event ev;
  ssize_t n = read(src, &ev, sizeof ev);
  if (n < 0) return errno == EAGAIN || errno == EINTR;
  if (n != (ssize_t)sizeof ev) return 0;
  if (ev.type != EV_KEY && ev.type != EV_REL && ev.type != EV_SYN && ev.type != EV_MSC)
    return 1;
  if (ev.type == EV_KEY) ev.code = swap_button(ev.code);
  return write(dst, &ev, sizeof ev) >= 0;
}

/* Espera un cambio en /dev/input (conexión del mouse) o, como máximo, timeout_ms. */
static void wait_hotplug(int ino, int timeout_ms) {
  char buf[4096];
  struct pollfd pfd = {.fd = ino, .events = POLLIN};
  if (ino < 0) {
    usleep(timeout_ms * 1000);
  } else if (poll(&pfd, 1, timeout_ms) > 0 && read(ino, buf, sizeof buf) < 0) {
    usleep(200000);
  }
}

/* Enumera los nodos de entrada para diagnosticar qué ve Android con el dock. */
static int list(void) {
  for (int i = 0; i < MAX_EVENTS; i++) {
    char path[32];
    snprintf(path, sizeof path, "/dev/input/event%d", i);
    int fd = open(path, O_RDONLY | O_CLOEXEC);
    if (fd < 0) continue;
    struct input_id id = {0};
    char name[128] = "-";
    unsigned long keys[NLONGS(KEY_CNT)] = {0}, rels[NLONGS(REL_CNT)] = {0};
    int mouse = read_caps(fd, &id, name, sizeof name, keys, rels);
    int physical = mouse && id.bustype != BUS_VIRTUAL && id.vendor != 0x0000 &&
                   !strstr(name, SRC_NAME);
    printf("%s %04x:%04x %-38s %s\n", path, id.vendor, id.product, name,
           !mouse ? "" : physical ? "SE INVIERTE" : "mouse virtual");
    close(fd);
  }
  return 0;
}

static int selftest(void) {
  int ok = swap_button(BTN_LEFT) == BTN_RIGHT && swap_button(BTN_RIGHT) == BTN_LEFT &&
           swap_button(BTN_MIDDLE) == BTN_MIDDLE && swap_button(BTN_SIDE) == BTN_SIDE;
  puts(ok ? "selftest ok" : "selftest FALLO");
  return !ok;
}

int main(int argc, char **argv) {
  if (argc > 1 && strcmp(argv[1], "--selftest") == 0) return selftest();
  if (argc > 1 && (strcmp(argv[1], "--list") == 0 || strcmp(argv[1], "--diag") == 0))
    return list();
  setvbuf(stdout, NULL, _IOLBF, 0);
  struct sigaction sa = {0};
  sa.sa_handler = on_signal; /* sin SA_RESTART: read()/poll() se interrumpen */
  sigaction(SIGTERM, &sa, NULL);
  sigaction(SIGINT, &sa, NULL);
  signal(SIGHUP, SIG_IGN);

  /* IN_ATTRIB: ueventd ajusta los permisos justo después de crear el nodo. */
  int ino = inotify_init1(IN_CLOEXEC | IN_NONBLOCK);
  if (ino >= 0 && inotify_add_watch(ino, "/dev/input", IN_CREATE | IN_ATTRIB) < 0) {
    close(ino);
    ino = -1;
  }

  int busy = 0; /* ya avisado de que otra app retiene los mouse */
  while (running) {
    struct source src[MAX_SRC];
    int n = collect(src, MAX_SRC);
    if (n == 0) {
      if (running) wait_hotplug(ino, 1000);
      continue;
    }

    /* Capturar primero: gana la carrera a otros mapeadores (p. ej. K2er). */
    int grabbed = 0;
    for (int i = 0; i < n; i++) {
      wait_released(src[i].fd);
      if (ioctl(src[i].fd, EVIOCGRAB, 1) < 0) {
        if (errno != EBUSY) perror("EVIOCGRAB");
        close(src[i].fd);
        continue;
      }
      src[grabbed++] = src[i];
    }
    if (grabbed == 0) {
      for (int i = 0; i < n; i++) close(src[i].fd);
      if (!busy) {
        puts("ocupado: otra app (¿K2er?) retiene el mouse; reintentando");
        busy = 1;
      }
      if (running) wait_hotplug(ino, 1000);
      continue;
    }

    struct caps caps;
    union_caps(src, grabbed, &caps);
    int dst = create_virtual(&caps);
    if (dst < 0) {
      perror("uinput");
      for (int i = 0; i < grabbed; i++) close(src[i].fd);
      if (running) wait_hotplug(ino, 1000);
      continue;
    }

    busy = 0;
    printf("clic invertido: activo (%d mouse)", grabbed);
    for (int i = 0; i < grabbed; i++) printf(" %s", src[i].path);
    putchar('\n');
    for (int i = 0; i < grabbed; i++) sync_pressed(src[i].fd, dst);

    /* Sesión: reenvía hasta que una fuente muera; cada 3 s mira si apareció otra. */
    int active = grabbed;
    while (running && active == grabbed) {
      struct pollfd pfd[1 + MAX_SRC];
      pfd[0] = (struct pollfd){.fd = ino, .events = POLLIN};
      for (int i = 0; i < grabbed; i++) pfd[1 + i] = (struct pollfd){.fd = src[i].fd, .events = POLLIN};
      if (poll(pfd, 1 + grabbed, 3000) <= 0) {
        /* Rescaneo periódico: sólo reengancha si cambió el conjunto de mouse. */
        struct source extra[MAX_SRC];
        int m = collect(extra, MAX_SRC);
        if (!same_sources(extra, m, src, grabbed)) active = -1;
        for (int i = 0; i < m; i++) close(extra[i].fd);
        continue;
      }
      if (pfd[0].revents & POLLIN) {
        char buf[4096];
        read(ino, buf, sizeof buf);
        usleep(150000); /* deja que ueventd ajuste permisos */
        struct source now[MAX_SRC];
        int m = collect(now, MAX_SRC);
        int same = same_sources(now, m, src, grabbed);
        for (int i = 0; i < m; i++) close(now[i].fd);
        /* Nuestro propio virtual también genera IN_CREATE: si nada cambió, seguir. */
        if (!same) active = -1;
        continue;
      }
      for (int i = 0; i < grabbed; i++) {
        if (pfd[1 + i].revents & POLLIN) {
          if (!relay(src[i].fd, dst)) active = i; /* fuente muerta */
        } else if (pfd[1 + i].revents) {
          active = i; /* error/HUP */
        }
      }
    }

    ioctl(dst, UI_DEV_DESTROY);
    close(dst);
    for (int i = 0; i < grabbed; i++) close(src[i].fd);
    puts("mouse liberado");
    if (active < 0 && running) wait_hotplug(ino, 300);
  }
  return 0;
}
