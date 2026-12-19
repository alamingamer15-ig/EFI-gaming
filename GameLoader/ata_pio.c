#include "fs/block.h"
#include <stdint.h>
#define DATA 0x1F0
#define COUNT 0x1F2
#define LBA0 0x1F3
#define LBA1 0x1F4
#define LBA2 0x1F5
#define DRIVE 0x1F6
#define STATUS 0x1F7
#define CMD 0x1F7
#define ALT 0x3F6
#define BSY 0x80
#define DRQ 0x08
#define ERR 0x01
#define LIMIT 0x10000000ull
static inline void ob(uint16_t p,uint8_t v){__asm__ volatile("outb %0,%1"::"a"(v),"Nd"(p));}
static inline uint8_t ib(uint16_t p){uint8_t v;__asm__ volatile("inb %1,%0":"=a"(v):"Nd"(p));return v;}
static inline void ins(uint16_t p,void*b,uint32_t n){__asm__ volatile("cld; rep insw":"+D"(b),"+c"(n):"d"(p):"memory");}
static inline void outs(uint16_t p,const void*b,uint32_t n){__asm__ volatile("cld; rep outsw":"+S"(b),"+c"(n):"d"(p));}
static int wait_status(int drq){for(uint32_t i=0;i<1000000;i++){uint8_t s=ib(ALT);if(!s||s==0xff)return -1;if(!(s&BSY)){if(s&ERR)return -1;if(!drq||(s&DRQ))return 0;}}return -1;}
static int transfer(uint64_t l,uint32_t n,void*b,int wr){if(!b||!n||l>=LIMIT||(uint64_t)n>LIMIT-l)return -1;uint8_t*p=b;while(n){uint32_t batch=n>255?255:n;if(wait_status(0))return -1;ob(DRIVE,0xe0|((l>>24)&15));for(int i=0;i<4;i++)(void)ib(ALT);ob(COUNT,batch);ob(LBA0,l);ob(LBA1,l>>8);ob(LBA2,l>>16);ob(CMD,wr?0x30:0x20);for(uint32_t i=0;i<batch;i++){if(wait_status(1))return -1;if(wr)outs(DATA,p,256);else ins(DATA,p,256);p+=512;l++;}if(wr){ob(CMD,0xe7);if(wait_status(0))return -1;}n-=batch;}return 0;}
static int rd(void*c,uint64_t l,uint32_t n,void*b){(void)c;return transfer(l,n,b,0);}
static int wr(void*c,uint64_t l,uint32_t n,const void*b){(void)c;return transfer(l,n,(void*)b,1);}
static int fl(void*c){(void)c;ob(DRIVE,0xe0);ob(CMD,0xe7);return wait_status(0);}
static const dnl_block_ops_t ops={rd,wr,fl};static dnl_block_device_t dev;
int gameloader_ata_init(void){return dnl_block_device_init(&dev,&ops,0,LIMIT,512,0);}
dnl_block_device_t*gameloader_ata_device(void){return &dev;}
