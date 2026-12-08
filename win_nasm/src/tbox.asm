; ============================================================================
; tbox.asm - tbox-style containers implemented in NASM (Win64, Microsoft x64 ABI)
;
; Containers: vector, list, hashmap, stack, queue
; All items are void * and are not owned by the container.
; ============================================================================

default rel

extern malloc
extern calloc
extern realloc
extern free

global tbox_vector_init
global tbox_vector_exit
global tbox_vector_append
global tbox_vector_get
global tbox_vector_set
global tbox_vector_pop
global tbox_vector_size
global tbox_vector_capacity

global tbox_list_init
global tbox_list_exit
global tbox_list_append
global tbox_list_prepend
global tbox_list_pop_front
global tbox_list_pop_back
global tbox_list_size

global tbox_hashmap_init
global tbox_hashmap_exit
global tbox_hashmap_set
global tbox_hashmap_get
global tbox_hashmap_del
global tbox_hashmap_size

global tbox_stack_init
global tbox_stack_exit
global tbox_stack_push
global tbox_stack_pop
global tbox_stack_top
global tbox_stack_size

global tbox_queue_init
global tbox_queue_exit
global tbox_queue_push
global tbox_queue_pop
global tbox_queue_front
global tbox_queue_size

section .text

; ============================================================================
; internal leaf helpers
; ============================================================================

; rcx = C string -> rax = FNV-1a 64-bit hash
hash_string:
    mov     rax, 0xcbf29ce484222325
    mov     r8, 0x100000001b3
    movzx   edx, byte [rcx]
.loop:
    test    dl, dl
    jz      .done
    xor     rax, rdx
    imul    rax, r8
    inc     rcx
    movzx   edx, byte [rcx]
    jmp     .loop
.done:
    ret

; rcx = C string -> rax = length
str_len:
    xor     eax, eax
.loop:
    cmp     byte [rcx + rax], 0
    je      .done
    inc     rax
    jmp     .loop
.done:
    ret

; rcx, rdx = C strings -> rax = 1 if equal, else 0
streq:
    mov     al, [rcx]
    mov     r8b, [rdx]
.loop:
    cmp     al, r8b
    jne     .no
    test    al, al
    jz      .yes
    inc     rcx
    inc     rdx
    mov     al, [rcx]
    mov     r8b, [rdx]
    jmp     .loop
.yes:
    mov     eax, 1
    ret
.no:
    xor     eax, eax
    ret

; ============================================================================
; vector
;   +0 data, +8 size, +16 cap
; ============================================================================

; tbox_vector *tbox_vector_init(size_t initial_cap)
tbox_vector_init:
    push    rbp
    mov     rbp, rsp
    push    rbx
    sub     rsp, 40                 ; shadow 32 + 8 local
    mov     rbx, rcx
    test    rbx, rbx
    jnz     .cap_ok
    mov     ebx, 8
.cap_ok:
    mov     ecx, 24
    call    malloc
    test    rax, rax
    jz      .fail
    mov     [rsp + 32], rax
    mov     rcx, rbx
    shl     rcx, 3
    call    malloc
    test    rax, rax
    jz      .free_struct
    mov     rdx, [rsp + 32]
    mov     [rdx + 0], rax
    mov     qword [rdx + 8], 0
    mov     [rdx + 16], rbx
    mov     rax, rdx
    jmp     .done
.free_struct:
    mov     rcx, [rsp + 32]
    call    free
.fail:
    xor     eax, eax
.done:
    add     rsp, 40
    pop     rbx
    pop     rbp
    ret

; void tbox_vector_exit(tbox_vector *v)
tbox_vector_exit:
    test    rcx, rcx
    jz      .ret
    push    rbp
    mov     rbp, rsp
    push    rbx
    sub     rsp, 40
    mov     rbx, rcx
    mov     rcx, [rbx]
    call    free
    mov     rcx, rbx
    call    free
    add     rsp, 40
    pop     rbx
    pop     rbp
.ret:
    ret

; int tbox_vector_append(tbox_vector *v, void *item)
tbox_vector_append:
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    rsi
    push    rdi
    push    r12
    sub     rsp, 32
    mov     rbx, rcx
    mov     rsi, rdx
    mov     rax, [rbx + 8]
    cmp     rax, [rbx + 16]
    jb      .space
    mov     r12, [rbx + 16]
    test    r12, r12
    jnz     .double
    mov     r12, 8
    jmp     .grow
.double:
    shl     r12, 1
.grow:
    mov     rcx, [rbx]
    mov     rdx, r12
    shl     rdx, 3
    call    realloc
    test    rax, rax
    jz      .fail
    mov     [rbx], rax
    mov     [rbx + 16], r12
.space:
    mov     rdx, [rbx]
    mov     rax, [rbx + 8]
    mov     [rdx + rax*8], rsi
    inc     rax
    mov     [rbx + 8], rax
    xor     eax, eax
    jmp     .done
.fail:
    mov     eax, -1
.done:
    add     rsp, 32
    pop     r12
    pop     rdi
    pop     rsi
    pop     rbx
    pop     rbp
    ret

; void *tbox_vector_get(const tbox_vector *v, size_t index)
tbox_vector_get:
    xor     eax, eax
    cmp     rdx, [rcx + 8]
    jae     .ret
    mov     rax, [rcx]
    mov     rax, [rax + rdx*8]
.ret:
    ret

; int tbox_vector_set(tbox_vector *v, size_t index, void *item)
tbox_vector_set:
    xor     eax, eax
    cmp     rdx, [rcx + 8]
    jae     .bad
    mov     r9, [rcx]
    mov     [r9 + rdx*8], r8
    ret
.bad:
    mov     eax, -1
    ret

; void *tbox_vector_pop(tbox_vector *v)
tbox_vector_pop:
    mov     rax, [rcx + 8]
    test    rax, rax
    jz      .empty
    dec     rax
    mov     [rcx + 8], rax
    mov     rdx, [rcx]
    mov     rax, [rdx + rax*8]
    ret
.empty:
    xor     eax, eax
    ret

; size_t tbox_vector_size(const tbox_vector *v)
tbox_vector_size:
    mov     rax, [rcx + 8]
    ret

; size_t tbox_vector_capacity(const tbox_vector *v)
tbox_vector_capacity:
    mov     rax, [rcx + 16]
    ret

; ============================================================================
; list
;   list: +0 head, +8 tail, +16 size
;   node: +0 next, +8 prev, +16 data
; ============================================================================

; tbox_list *tbox_list_init(void)
tbox_list_init:
    push    rbp
    mov     rbp, rsp
    sub     rsp, 32
    mov     ecx, 24
    call    malloc
    test    rax, rax
    jz      .fail
    mov     qword [rax + 0], 0
    mov     qword [rax + 8], 0
    mov     qword [rax + 16], 0
    jmp     .done
.fail:
    xor     eax, eax
.done:
    add     rsp, 32
    pop     rbp
    ret

; void tbox_list_exit(tbox_list *l)
tbox_list_exit:
    test    rcx, rcx
    jz      .ret
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    rsi
    sub     rsp, 48
    mov     [rsp + 32], rcx
    mov     rbx, [rcx]
.loop:
    test    rbx, rbx
    jz      .free_list
    mov     rsi, [rbx]
    mov     rcx, rbx
    call    free
    mov     rbx, rsi
    jmp     .loop
.free_list:
    mov     rcx, [rsp + 32]
    call    free
    add     rsp, 48
    pop     rsi
    pop     rbx
    pop     rbp
.ret:
    ret

; int tbox_list_append(tbox_list *l, void *item)
tbox_list_append:
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    rsi
    sub     rsp, 32
    mov     rbx, rcx
    mov     rsi, rdx
    mov     ecx, 24
    call    malloc
    test    rax, rax
    jz      .fail
    mov     qword [rax + 0], 0
    mov     rdx, [rbx + 8]
    mov     [rax + 8], rdx
    mov     [rax + 16], rsi
    test    rdx, rdx
    jz      .first
    mov     [rdx + 0], rax
    jmp     .set_tail
.first:
    mov     [rbx + 0], rax
.set_tail:
    mov     [rbx + 8], rax
    inc     qword [rbx + 16]
    xor     eax, eax
    jmp     .done
.fail:
    mov     eax, -1
.done:
    add     rsp, 32
    pop     rsi
    pop     rbx
    pop     rbp
    ret

; int tbox_list_prepend(tbox_list *l, void *item)
tbox_list_prepend:
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    rsi
    sub     rsp, 32
    mov     rbx, rcx
    mov     rsi, rdx
    mov     ecx, 24
    call    malloc
    test    rax, rax
    jz      .fail
    mov     rdx, [rbx + 0]
    mov     [rax + 0], rdx
    mov     qword [rax + 8], 0
    mov     [rax + 16], rsi
    test    rdx, rdx
    jz      .first
    mov     [rdx + 8], rax
    jmp     .set_head
.first:
    mov     [rbx + 8], rax
.set_head:
    mov     [rbx + 0], rax
    inc     qword [rbx + 16]
    xor     eax, eax
    jmp     .done
.fail:
    mov     eax, -1
.done:
    add     rsp, 32
    pop     rsi
    pop     rbx
    pop     rbp
    ret

; void *tbox_list_pop_front(tbox_list *l)
tbox_list_pop_front:
    mov     rax, [rcx + 0]
    test    rax, rax
    jz      .empty
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    sub     rsp, 32
    mov     rbx, rax
    mov     rdx, [rax + 0]
    mov     [rcx + 0], rdx
    test    rdx, rdx
    jz      .was_only
    mov     qword [rdx + 8], 0
    jmp     .fin
.was_only:
    mov     qword [rcx + 8], 0
.fin:
    dec     qword [rcx + 16]
    mov     r12, [rbx + 16]
    mov     rcx, rbx
    call    free
    mov     rax, r12
    add     rsp, 32
    pop     r12
    pop     rbx
    pop     rbp
    ret
.empty:
    xor     eax, eax
    ret

; void *tbox_list_pop_back(tbox_list *l)
tbox_list_pop_back:
    mov     rax, [rcx + 8]
    test    rax, rax
    jz      .empty
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    sub     rsp, 32
    mov     rbx, rax
    mov     rdx, [rax + 8]
    mov     [rcx + 8], rdx
    test    rdx, rdx
    jz      .was_only
    mov     qword [rdx + 0], 0
    jmp     .fin
.was_only:
    mov     qword [rcx + 0], 0
.fin:
    dec     qword [rcx + 16]
    mov     r12, [rbx + 16]
    mov     rcx, rbx
    call    free
    mov     rax, r12
    add     rsp, 32
    pop     r12
    pop     rbx
    pop     rbp
    ret
.empty:
    xor     eax, eax
    ret

; size_t tbox_list_size(const tbox_list *l)
tbox_list_size:
    mov     rax, [rcx + 16]
    ret

; ============================================================================
; hashmap
;   map:  +0 buckets, +8 cap, +16 size
;   node: +0 next, +8 hash, +16 key, +24 value
; ============================================================================

; internal: int hm_grow(tbox_hashmap *m)
hm_grow:
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    rsi
    push    rdi
    push    r12
    push    r13
    sub     rsp, 40
    mov     rbx, rcx
    mov     r12, [rbx + 8]
    mov     r13, r12
    shl     r13, 1
    mov     rcx, r13
    mov     edx, 8
    call    calloc
    test    rax, rax
    jz      .fail
    mov     rdi, rax
    mov     rsi, [rbx]
    xor     ecx, ecx
.scan:
    cmp     rcx, r12
    jae     .scanned
    mov     rax, [rsi + rcx*8]
.chain:
    test    rax, rax
    jz      .next_bucket
    mov     r10, [rax + 0]
    mov     rdx, [rax + 8]
    mov     r8, r13
    dec     r8
    and     rdx, r8
    mov     r9, [rdi + rdx*8]
    mov     [rax + 0], r9
    mov     [rdi + rdx*8], rax
    mov     rax, r10
    jmp     .chain
.next_bucket:
    inc     rcx
    jmp     .scan
.scanned:
    mov     rcx, rsi
    call    free
    mov     [rbx + 0], rdi
    mov     [rbx + 8], r13
    xor     eax, eax
    jmp     .done
.fail:
    mov     eax, -1
.done:
    add     rsp, 40
    pop     r13
    pop     r12
    pop     rdi
    pop     rsi
    pop     rbx
    pop     rbp
    ret

; tbox_hashmap *tbox_hashmap_init(size_t initial_cap)
tbox_hashmap_init:
    push    rbp
    mov     rbp, rsp
    push    rbx
    sub     rsp, 40
    mov     rbx, rcx
    cmp     rbx, 16
    jae     .round
    mov     ebx, 16
.round:
    mov     rax, 16
.round_loop:
    cmp     rax, rbx
    jae     .rounded
    shl     rax, 1
    jmp     .round_loop
.rounded:
    mov     rbx, rax
    mov     ecx, 24
    call    malloc
    test    rax, rax
    jz      .fail
    mov     [rsp + 32], rax
    mov     rcx, rbx
    mov     edx, 8
    call    calloc
    test    rax, rax
    jz      .free_struct
    mov     rdx, [rsp + 32]
    mov     [rdx + 0], rax
    mov     [rdx + 8], rbx
    mov     qword [rdx + 16], 0
    mov     rax, rdx
    jmp     .done
.free_struct:
    mov     rcx, [rsp + 32]
    call    free
.fail:
    xor     eax, eax
.done:
    add     rsp, 40
    pop     rbx
    pop     rbp
    ret

; void tbox_hashmap_exit(tbox_hashmap *m)
tbox_hashmap_exit:
    test    rcx, rcx
    jz      .ret
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    rsi
    push    rdi
    push    r12
    push    r13
    sub     rsp, 64
    mov     rbx, rcx
    mov     rsi, [rbx + 0]
    mov     r12, [rbx + 8]
    xor     r13d, r13d
.bucket:
    cmp     r13, r12
    jae     .free_all
    mov     rdi, [rsi + r13*8]
.node:
    test    rdi, rdi
    jz      .next_bucket
    mov     rax, [rdi + 0]
    mov     [rsp + 32], rax
    mov     rcx, [rdi + 16]
    call    free
    mov     rcx, rdi
    call    free
    mov     rdi, [rsp + 32]
    jmp     .node
.next_bucket:
    inc     r13
    jmp     .bucket
.free_all:
    mov     rcx, rsi
    call    free
    mov     rcx, rbx
    call    free
    add     rsp, 64
    pop     r13
    pop     r12
    pop     rdi
    pop     rsi
    pop     rbx
    pop     rbp
.ret:
    ret

; int tbox_hashmap_set(tbox_hashmap *m, const char *key, void *value)
tbox_hashmap_set:
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    rsi
    push    rdi
    push    r12
    push    r13
    sub     rsp, 64
    mov     rbx, rcx
    mov     rsi, rdx
    mov     rdi, r8

    ; grow when size >= cap - cap/4
    mov     rax, [rbx + 8]
    mov     rdx, rax
    shr     rdx, 2
    sub     rax, rdx
    cmp     [rbx + 16], rax
    jb      .no_grow
    mov     rcx, rbx
    call    hm_grow
    test    eax, eax
    js      .fail
.no_grow:
    mov     rcx, rsi
    call    hash_string
    mov     r12, rax
    mov     r13, [rbx + 8]
    dec     r13
    and     r13, rax
    mov     [rsp + 48], r13
    mov     rdx, [rbx + 0]
    mov     rax, [rdx + r13*8]
.check:
    test    rax, rax
    jz      .insert
    mov     [rsp + 32], rax
    mov     rcx, [rax + 16]
    mov     rdx, rsi
    call    streq
    mov     rdx, [rsp + 32]
    test    eax, eax
    jnz     .update
    mov     rax, [rdx + 0]
    jmp     .check
.update:
    mov     [rdx + 24], rdi
    xor     eax, eax
    jmp     .done

.insert:
    mov     ecx, 32
    call    malloc
    test    rax, rax
    jz      .fail
    mov     [rsp + 32], rax
    mov     rcx, rsi
    call    str_len
    mov     r13, rax
    lea     rcx, [rax + 1]
    call    malloc
    test    rax, rax
    jz      .free_node
    mov     [rsp + 40], rax
    mov     rcx, rax
    mov     rdx, rsi
    lea     r8, [r13 + 1]
.copy_key:
    test    r8, r8
    jz      .copied
    mov     al, [rdx]
    mov     [rcx], al
    inc     rdx
    inc     rcx
    dec     r8
    jmp     .copy_key
.copied:
    mov     rax, [rsp + 32]
    mov     rdx, [rsp + 40]
    mov     [rax + 16], rdx
    mov     [rax + 8], r12
    mov     [rax + 24], rdi
    mov     rcx, [rsp + 48]
    mov     rdx, [rbx + 0]
    mov     r8, [rdx + rcx*8]
    mov     [rax + 0], r8
    mov     [rdx + rcx*8], rax
    inc     qword [rbx + 16]
    xor     eax, eax
    jmp     .done
.free_node:
    mov     rcx, [rsp + 32]
    call    free
.fail:
    mov     eax, -1
.done:
    add     rsp, 64
    pop     r13
    pop     r12
    pop     rdi
    pop     rsi
    pop     rbx
    pop     rbp
    ret

; void *tbox_hashmap_get(const tbox_hashmap *m, const char *key)
tbox_hashmap_get:
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    rsi
    push    rdi
    sub     rsp, 32
    mov     rbx, rcx
    mov     rsi, rdx
    mov     rcx, rsi
    call    hash_string
    mov     rdx, [rbx + 8]
    dec     rdx
    and     rax, rdx
    mov     rdx, [rbx + 0]
    mov     rdi, [rdx + rax*8]
.loop:
    test    rdi, rdi
    jz      .miss
    mov     rcx, [rdi + 16]
    mov     rdx, rsi
    call    streq
    test    eax, eax
    jnz     .hit
    mov     rdi, [rdi + 0]
    jmp     .loop
.hit:
    mov     rax, [rdi + 24]
    jmp     .done
.miss:
    xor     eax, eax
.done:
    add     rsp, 32
    pop     rdi
    pop     rsi
    pop     rbx
    pop     rbp
    ret

; int tbox_hashmap_del(tbox_hashmap *m, const char *key)
tbox_hashmap_del:
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    rsi
    push    rdi
    push    r12
    push    r13
    sub     rsp, 64
    mov     rbx, rcx
    mov     rsi, rdx
    mov     rcx, rsi
    call    hash_string
    mov     r13, [rbx + 8]
    dec     r13
    and     r13, rax
    mov     rdx, [rbx + 0]
    mov     rdi, [rdx + r13*8]
    xor     r12d, r12d
.loop:
    test    rdi, rdi
    jz      .miss
    mov     rcx, [rdi + 16]
    mov     rdx, rsi
    call    streq
    test    eax, eax
    jnz     .found
    mov     r12, rdi
    mov     rdi, [rdi + 0]
    jmp     .loop
.found:
    mov     rax, [rdi + 0]
    test    r12, r12
    jz      .head
    mov     [r12 + 0], rax
    jmp     .unlinked
.head:
    mov     rdx, [rbx + 0]
    mov     [rdx + r13*8], rax
.unlinked:
    mov     rcx, [rdi + 16]
    call    free
    mov     rcx, rdi
    call    free
    dec     qword [rbx + 16]
    xor     eax, eax
    jmp     .done
.miss:
    mov     eax, -1
.done:
    add     rsp, 64
    pop     r13
    pop     r12
    pop     rdi
    pop     rsi
    pop     rbx
    pop     rbp
    ret

; size_t tbox_hashmap_size(const tbox_hashmap *m)
tbox_hashmap_size:
    mov     rax, [rcx + 16]
    ret

; ============================================================================
; stack
;   +0 data, +8 size, +16 cap
; ============================================================================

; tbox_stack *tbox_stack_init(size_t initial_cap)
tbox_stack_init:
    push    rbp
    mov     rbp, rsp
    push    rbx
    sub     rsp, 40
    mov     rbx, rcx
    test    rbx, rbx
    jnz     .cap_ok
    mov     ebx, 8
.cap_ok:
    mov     ecx, 24
    call    malloc
    test    rax, rax
    jz      .fail
    mov     [rsp + 32], rax
    mov     rcx, rbx
    shl     rcx, 3
    call    malloc
    test    rax, rax
    jz      .free_struct
    mov     rdx, [rsp + 32]
    mov     [rdx + 0], rax
    mov     qword [rdx + 8], 0
    mov     [rdx + 16], rbx
    mov     rax, rdx
    jmp     .done
.free_struct:
    mov     rcx, [rsp + 32]
    call    free
.fail:
    xor     eax, eax
.done:
    add     rsp, 40
    pop     rbx
    pop     rbp
    ret

; void tbox_stack_exit(tbox_stack *s)
tbox_stack_exit:
    test    rcx, rcx
    jz      .ret
    push    rbp
    mov     rbp, rsp
    push    rbx
    sub     rsp, 40
    mov     rbx, rcx
    mov     rcx, [rbx]
    call    free
    mov     rcx, rbx
    call    free
    add     rsp, 40
    pop     rbx
    pop     rbp
.ret:
    ret

; int tbox_stack_push(tbox_stack *s, void *item)
tbox_stack_push:
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    rsi
    push    rdi
    push    r12
    sub     rsp, 32
    mov     rbx, rcx
    mov     rsi, rdx
    mov     rax, [rbx + 8]
    cmp     rax, [rbx + 16]
    jb      .space
    mov     r12, [rbx + 16]
    test    r12, r12
    jnz     .double
    mov     r12, 8
    jmp     .grow
.double:
    shl     r12, 1
.grow:
    mov     rcx, [rbx]
    mov     rdx, r12
    shl     rdx, 3
    call    realloc
    test    rax, rax
    jz      .fail
    mov     [rbx], rax
    mov     [rbx + 16], r12
.space:
    mov     rdx, [rbx]
    mov     rax, [rbx + 8]
    mov     [rdx + rax*8], rsi
    inc     rax
    mov     [rbx + 8], rax
    xor     eax, eax
    jmp     .done
.fail:
    mov     eax, -1
.done:
    add     rsp, 32
    pop     r12
    pop     rdi
    pop     rsi
    pop     rbx
    pop     rbp
    ret

; void *tbox_stack_pop(tbox_stack *s)
tbox_stack_pop:
    mov     rax, [rcx + 8]
    test    rax, rax
    jz      .empty
    dec     rax
    mov     [rcx + 8], rax
    mov     rdx, [rcx]
    mov     rax, [rdx + rax*8]
    ret
.empty:
    xor     eax, eax
    ret

; void *tbox_stack_top(const tbox_stack *s)
tbox_stack_top:
    mov     rax, [rcx + 8]
    test    rax, rax
    jz      .empty
    dec     rax
    mov     rdx, [rcx]
    mov     rax, [rdx + rax*8]
    ret
.empty:
    xor     eax, eax
    ret

; size_t tbox_stack_size(const tbox_stack *s)
tbox_stack_size:
    mov     rax, [rcx + 8]
    ret

; ============================================================================
; queue
;   +0 data, +8 head, +16 tail, +24 size, +32 cap
; ============================================================================

; round rbx up to a power of two >= 8
queue_cap:
    cmp     rbx, 8
    jae     .round
    mov     ebx, 8
.round:
    mov     rax, 8
.loop:
    cmp     rax, rbx
    jae     .done
    shl     rax, 1
    jmp     .loop
.done:
    mov     rbx, rax
    ret

; tbox_queue *tbox_queue_init(size_t initial_cap)
tbox_queue_init:
    push    rbp
    mov     rbp, rsp
    push    rbx
    sub     rsp, 40
    mov     rbx, rcx
    call    queue_cap
    mov     ecx, 40
    call    malloc
    test    rax, rax
    jz      .fail
    mov     [rsp + 32], rax
    mov     rcx, rbx
    shl     rcx, 3
    call    malloc
    test    rax, rax
    jz      .free_struct
    mov     rdx, [rsp + 32]
    mov     [rdx + 0], rax
    mov     qword [rdx + 8], 0
    mov     qword [rdx + 16], 0
    mov     qword [rdx + 24], 0
    mov     [rdx + 32], rbx
    mov     rax, rdx
    jmp     .done
.free_struct:
    mov     rcx, [rsp + 32]
    call    free
.fail:
    xor     eax, eax
.done:
    add     rsp, 40
    pop     rbx
    pop     rbp
    ret

; void tbox_queue_exit(tbox_queue *q)
tbox_queue_exit:
    test    rcx, rcx
    jz      .ret
    push    rbp
    mov     rbp, rsp
    push    rbx
    sub     rsp, 40
    mov     rbx, rcx
    mov     rcx, [rbx]
    call    free
    mov     rcx, rbx
    call    free
    add     rsp, 40
    pop     rbx
    pop     rbp
.ret:
    ret

; int tbox_queue_push(tbox_queue *q, void *item)
tbox_queue_push:
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    rsi
    push    rdi
    push    r12
    push    r13
    sub     rsp, 40
    mov     rbx, rcx
    mov     rsi, rdx
    mov     rax, [rbx + 24]
    cmp     rax, [rbx + 32]
    jb      .space

    mov     r12, [rbx + 32]
    shl     r12, 1
    mov     rcx, r12
    shl     rcx, 3
    call    malloc
    test    rax, rax
    jz      .fail
    mov     r13, rax
    mov     rcx, [rbx + 24]         ; size
    xor     edx, edx                ; i
    mov     r8, [rbx + 8]           ; head
    mov     r9, [rbx + 0]           ; old data
    mov     r10, [rbx + 32]         ; old cap
    dec     r10                     ; mask
.copy:
    cmp     rdx, rcx
    jae     .copied
    mov     r11, r8
    add     r11, rdx
    and     r11, r10
    mov     r11, [r9 + r11*8]
    mov     [r13 + rdx*8], r11
    inc     rdx
    jmp     .copy
.copied:
    mov     rcx, r9
    call    free
    mov     [rbx + 0], r13
    mov     qword [rbx + 8], 0
    mov     rax, [rbx + 24]
    mov     [rbx + 16], rax         ; tail = size
    mov     [rbx + 32], r12
.space:
    mov     rax, [rbx + 16]         ; tail
    mov     rdx, [rbx + 0]
    mov     [rdx + rax*8], rsi
    inc     rax
    mov     rdx, [rbx + 32]
    dec     rdx
    and     rax, rdx
    mov     [rbx + 16], rax
    inc     qword [rbx + 24]
    xor     eax, eax
    jmp     .done
.fail:
    mov     eax, -1
.done:
    add     rsp, 40
    pop     r13
    pop     r12
    pop     rdi
    pop     rsi
    pop     rbx
    pop     rbp
    ret

; void *tbox_queue_pop(tbox_queue *q)
tbox_queue_pop:
    mov     rax, [rcx + 24]
    test    rax, rax
    jz      .empty
    mov     rdx, [rcx + 0]
    mov     r8, [rcx + 8]
    mov     r9, [rdx + r8*8]
    inc     r8
    mov     rdx, [rcx + 32]
    dec     rdx
    and     r8, rdx
    mov     [rcx + 8], r8
    dec     qword [rcx + 24]
    mov     rax, r9
    ret
.empty:
    xor     eax, eax
    ret

; void *tbox_queue_front(const tbox_queue *q)
tbox_queue_front:
    mov     rax, [rcx + 24]
    test    rax, rax
    jz      .empty
    mov     rdx, [rcx + 0]
    mov     rax, [rcx + 8]
    mov     rax, [rdx + rax*8]
    ret
.empty:
    xor     eax, eax
    ret

; size_t tbox_queue_size(const tbox_queue *q)
tbox_queue_size:
    mov     rax, [rcx + 24]
    ret
