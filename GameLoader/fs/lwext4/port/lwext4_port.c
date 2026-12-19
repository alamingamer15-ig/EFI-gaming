#include <stddef.h>
#include <stdint.h>
#include <string.h>

#define HEAP_SIZE (64u * 1024u)
static union { uint64_t align; uint8_t bytes[HEAP_SIZE]; } heap;
typedef struct { size_t size; } alloc_header_t;
static size_t heap_used;

static void *heap_alloc(size_t size) {
    if (!size) size = 1;
    if (size > SIZE_MAX - sizeof(alloc_header_t) - 15u) return 0;
    size = (size + 15u) & ~(size_t)15u;
    size_t total = sizeof(alloc_header_t) + size;
    if (total > HEAP_SIZE - heap_used) return 0;
    alloc_header_t *h = (alloc_header_t *)(heap.bytes + heap_used);
    h->size = size;
    heap_used += total;
    return h + 1;
}

void *ext4_user_malloc(size_t size) { return heap_alloc(size); }
void *ext4_user_calloc(size_t count, size_t size) {
    if (count && size > SIZE_MAX / count) return 0;
    size_t n = count * size;
    void *p = heap_alloc(n);
    if (p) memset(p, 0, n);
    return p;
}
void ext4_user_free(void *ptr) { (void)ptr; }
void *ext4_user_realloc(void *ptr, size_t size) {
    if (!ptr) return heap_alloc(size);
    if (!size) return 0;
    alloc_header_t *h = (alloc_header_t *)ptr - 1;
    void *next = heap_alloc(size);
    if (!next) return 0;
    size_t n = h->size < size ? h->size : size;
    memcpy(next, ptr, n);
    return next;
}

/* lwext4 is configured to use the allocator above. These standard names are
 * also provided for any upstream helper compiled without ext4_malloc macros. */
void *malloc(size_t n) { return ext4_user_malloc(n); }
void *calloc(size_t n, size_t s) { return ext4_user_calloc(n, s); }
void *realloc(void *p, size_t n) { return ext4_user_realloc(p, n); }
void free(void *p) { ext4_user_free(p); }

void *memcpy(void *dst, const void *src, size_t n) {
    uint8_t *d = dst; const uint8_t *s = src;
    for (size_t i = 0; i < n; ++i) d[i] = s[i];
    return dst;
}
void *memmove(void *dst, const void *src, size_t n) {
    uint8_t *d = dst; const uint8_t *s = src;
    if (d < s) for (size_t i=0;i<n;i++) d[i]=s[i];
    else if (d > s) for (size_t i=n;i;i--) d[i-1]=s[i-1];
    return dst;
}
void *memset(void *dst, int c, size_t n) {
    uint8_t *d = dst; for (size_t i=0;i<n;i++) d[i]=(uint8_t)c; return dst;
}
int memcmp(const void *a, const void *b, size_t n) {
    const uint8_t *x=a,*y=b; for(size_t i=0;i<n;i++) if(x[i]!=y[i]) return x[i]<y[i]?-1:1; return 0;
}
size_t strlen(const char *s) { size_t n=0; while(s[n]) n++; return n; }
int strcmp(const char *a,const char *b) { while(*a&&*a==*b){a++;b++;} return (uint8_t)*a-(uint8_t)*b; }
int strncmp(const char *a,const char *b,size_t n) { for(size_t i=0;i<n;i++){uint8_t x=a[i],y=b[i];if(x!=y)return x-y;if(!x)return 0;}return 0; }
char *strcpy(char *d,const char *s) { char *r=d; while((*d++=*s++)); return r; }
char *strncpy(char *d,const char *s,size_t n) { size_t i=0;for(;i<n&&s[i];i++)d[i]=s[i];for(;i<n;i++)d[i]=0;return d; }
char *strchr(const char *s,int c) { for(;;s++){if(*s==(char)c)return (char*)s;if(!*s)return 0;} }
char *strrchr(const char *s,int c) { const char *r=0;for(;;s++){if(*s==(char)c)r=s;if(!*s)break;}return (char*)r; }


/* Freestanding qsort: in-place heapsort with O(1) auxiliary storage. */
static void qsort_swap(unsigned char *a, unsigned char *b, size_t width) {
    while (width--) {
        unsigned char t = *a;
        *a++ = *b;
        *b++ = t;
    }
}

static void qsort_sift(unsigned char *base, size_t root, size_t count,
                       size_t width,
                       int (*compare)(const void *, const void *)) {
    for (;;) {
        size_t child = root * 2u + 1u;
        if (child >= count)
            return;
        if (child + 1u < count &&
            compare(base + child * width,
                    base + (child + 1u) * width) < 0)
            ++child;
        if (compare(base + root * width, base + child * width) >= 0)
            return;
        qsort_swap(base + root * width, base + child * width, width);
        root = child;
    }
}

void qsort(void *array, size_t count, size_t width,
           int (*compare)(const void *, const void *)) {
    unsigned char *base = (unsigned char *)array;
    if (!base || !compare || count < 2u || !width)
        return;

    /* Build a max heap. */
    for (size_t start = count / 2u; start > 0u; --start)
        qsort_sift(base, start - 1u, count, width, compare);

    /* Repeatedly move the maximum to the end. */
    for (size_t end = count; end > 1u; --end) {
        qsort_swap(base, base + (end - 1u) * width, width);
        qsort_sift(base, 0u, end - 1u, width, compare);
    }
}
