/* consolefont - carrega fonte .psf/.psfu no framebuffer console (fbcon)
 * via ioctl KDFONTOP (KD_FONT_OP_SET), sem depender do pacote kbd.
 * Uso: consolefont /usr/share/consolefonts/ter-u32n.psfu [/dev/tty1]
 * Padrao de console: /dev/tty0 (vc atual). kernels fbcon aceitam
 * glyph width 1..32, height <=32 (PSF2 de 16x32 do Terminus passa). */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <sys/ioctl.h>

struct console_font_op {
    unsigned int op;        /* KD_FONT_OP_SET=0 */
    unsigned int flags;     /* KD_FONT_FLAG_DONT_RECALC=1 */
    unsigned int width, height, charcount;
    unsigned char *data;
};
#define KD_FONT_OP_SET        0
#define KD_FONT_FLAG_DONT_RECALC 1
#define KDFONTOP              0x4B72

int main(int argc, char **argv)
{
    const char *tty = (argc > 2) ? argv[2] : "/dev/tty0";
    FILE *f;
    unsigned char *data = NULL;
    size_t len = 0, cap = 1 << 20;
    unsigned char b[8192];
    size_t n;
    unsigned int width = 8, height = 16, charcount = 256;
    int fd, rc;

    if (argc < 2) { fprintf(stderr, "uso: consolefont ARQUIVO.psfu [/dev/ttyN]\n"); return 2; }

    f = fopen(argv[1], "rb");
    if (!f) { perror(argv[1]); return 1; }
    data = malloc(cap);
    if (!data) { perror("malloc"); return 1; }
    while ((n = fread(b, 1, sizeof(b), f)) > 0) {
        if (len + n > cap) { cap <<= 1; data = realloc(data, cap); if (!data) { perror("realloc"); return 1; } }
        memcpy(data + len, b, n); len += n;
    }
    fclose(f);

    if (len >= 4 && data[0] == 0x72 && data[1] == 0xB5 && data[2] == 0x4A && data[3] == 0x86) {
        /* PSF2 (flavor kbd/console, confirmado empiricamente em ter-u*.psf
         * do Fedora/terminus): layout do header a partir do offset 8:
         *  +8  headersize (32 — glyphs começam aí)
         *  +12 flags (bit unicode)
         *  +16 charcount   +20 charsize (bytes/glyph)
         *  +24 height      +28 width
         * (seguido da tabela unicode em UTF-8 separada por 0xFF — ignora) */
        #define LE32(p) ((unsigned int)(p)[0] | ((unsigned int)(p)[1] << 8) | \
                         ((unsigned int)(p)[2] << 16) | ((unsigned int)(p)[3] << 24))
        if (len < 40) { fprintf(stderr, "consolefont: PSF2 header invalido\n"); return 1; }
        {
            unsigned long hdr = LE32(data + 8);
            charcount = LE32(data + 16);
            unsigned int charsize = LE32(data + 20);
            height = LE32(data + 24);
            width = LE32(data + 28);
            if (hdr > len || charcount == 0 || charsize == 0 ||
                height == 0 || width == 0 || width > 32 || height > 32) {
                fprintf(stderr, "consolefont: PSF2 header invalido\n"); return 1;
            }
            /* glyphs = charcount * charsize a partir de hdr (copia pro kernel
             * com rowsize de width; se charsize diverge de height*(w+7)/8
             * (fontes 6/7/9px de largura), fbcon recusa — aviso e sai) */
            unsigned int rowsize = (width + 7) / 8;
            if (charsize != (unsigned)height * rowsize) {
                fprintf(stderr,
                        "consolefont: aviso charsize %u != %u*%u (glyph %ux%u) recusando\n",
                        charsize, height, rowsize, width, height);
                if (charsize % height != 0) return 1;
                /* tenta inferir width pelos bytes do glyph */
                rowsize = charsize / height;
                width = rowsize * 8;
                if (width > 32) return 1;
            }
            unsigned long need = (unsigned long)charcount * charsize;
            if (hdr + need > len) {
                fprintf(stderr, "consolefont: PSF2 truncado (%lu precisava)\n", need);
                return 1;
            }
            memmove(data, data + hdr, need);
        }
        #undef LE32
    } else if (len >= 4 && data[0] == 0x36 && data[1] == 0x04) {
        /* PSF1: mode(2) charsize(3); 512 chars se mode bit 0 */
        height = data[3];
        width = 8;
        charcount = (data[2] & 0x01) ? 512 : 256;
    } else {
        fprintf(stderr, "consolefont: formato desconhecido (PSF1/PSF2 only)\n");
        return 1;
    }

    if (height > 32 || width > 32) {
        fprintf(stderr, "consolefont: fonte %ux%u fora do limite fbcon (max 32x32)\n", width, height);
        return 1;
    }

    fd = open(tty, O_RDONLY);
    if (fd < 0) { perror(tty); return 1; }

    {
        struct console_font_op fo;
        memset(&fo, 0, sizeof(fo));
        fo.op = KD_FONT_OP_SET;
        /* flags=0: RECALC ON — fbcon redimensiona linhas/colunas p/ nova fonte */
        fo.width = width;
        fo.height = height;
        fo.charcount = charcount;
        fo.data = data;
        rc = ioctl(fd, KDFONTOP, &fo);
        if (rc != 0) { perror("ioctl KDFONTOP"); close(fd); return 1; }
    }
    close(fd);
    fprintf(stderr, "consolefont: %ux%u, %u glyphs aplicados em %s\n", width, height, charcount, tty);
    return 0;
}
