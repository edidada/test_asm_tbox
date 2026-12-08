; ============================================================================
; tbox.asm - tbox-style containers in NASM (Linux x86-64, System V AMD64 ABI)
;
; Containers: vector, list, hashmap, stack, queue
; All items are void * and are not owned by the container.
;
; System V AMD64 ABI notes:
;   args: rdi, rsi, rdx, rcx, r8, r9; return: rax
;   rsp % 16 == 8 at function entry, so it must be 0 before every call
;   no shadow space; callee-saved: rbx, rbp, r12-r15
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

; rdi = C string -> rax = FNV-1a 64-bit hash
hash_string:
    mov     rax, 0xcbf29ce484222325
    mov     r8, 0x100000001b3
    movzx   edx, byte [rdi]
.loop:
    test    dl, dl
    jz      .done
    xor     rax, rdx
    imul    rax, r8
    inc     rdi
    movzx   edx, byte [rdi]
    jmp     .loop
.done:
    ret

; rdi = C string -> rax = length
str_len:
    xor     eax, eax
.loop:
    cmp     byte [rdi + rax], 0
    je      .done
    inc     rax
    jmp     .loop
.done:
    ret

; rdi, rsi = C strings -> rax = 1 if equal, else 0
streq:
    mov     al, [rdi]
    mov     r8b, [rsi]
.loop:
    cmp     al, r8b
    jne     .no
    test    al, al
    jz      .yes
    inc     rdi
    inc     rsi
    mov     al, [rdi]
    mov     r8b, [rsi]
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
    sub     rsp, 24                 ; 8 (rbx) + 24 = 32 -> rsp % 16 == 0
    mov     rbx, rdi
    test    rbx, rbx
    jnz     .cap_ok
    mov     ebx, 8
.cap_ok:
    mov     edi, 24
    call    malloc wrt ..plt
    test    rax, rax
    jz      .fail
    mov     [rsp], rax
    mov     rdi, rbx
    shl     rdi, 3
    call    malloc wrt ..plt
    test    rax, rax
    jz      .free_struct
    mov     rdx, [rsp]
    mov     [rdx + 0], rax
    mov     qword [rdx + 8], 0
    mov     [rdx + 16], rbx
    mov     rax, rdx
    jmp     .done
.free_struct:
    mov     rdi, [rsp]
    call    free wrt ..plt
.fail:
    xor     eax, eax
.done:
    add     rsp, 24
    pop     rbx
    pop     rbp
    ret

; void tbox_vector_exit(tbox_vector *v)
tbox_vector_exit:
    test    rdi, rdi
    jz      .ret
    push    rbp
    mov     rbp, rsp
    push    rbx
    sub     rsp, 8
    mov     rbx, rdi
    mov     rdi, [rbx]
    call    free wrt ..plt
    mov     rdi, rbx
    call    free wrt ..plt
    add     rsp, 8
    pop     rbx
    pop     rbp
.ret:
    ret

; int tbox_vector_append(tbox_vector *v, void *item)
tbox_vector_append:
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13
    sub     rsp, 8
    mov     rbx, rdi
    mov     r12, rsi
    mov     rax, [rbx + 8]
    cmp     rax, [rbx + 16]
    jb      .space
    mov     r13, [rbx + 16]
    test    r13, r13
    jnz     .double
    mov     r13d, 8
    jmp     .grow
.double:
    shl     r13, 1
.grow:
    mov     rdi, [rbx]
    mov     rsi, r13
    shl     rsi, 3
    call    realloc wrt ..plt
    test    rax, rax
    jz      .fail
    mov     [rbx], rax
    mov     [rbx + 16], r13
.space:
    mov     rdx, [rbx]
    mov     rax, [rbx + 8]
    mov     [rdx + rax*8], r12
    inc     rax
    mov     [rbx + 8], rax
    xor     eax, eax
    jmp     .done
.fail:
    mov     eax, -1
.done:
    add     rsp, 8
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret

; void *tbox_vector_get(const tbox_vector *v, size_t index)
tbox_vector_get:
    xor     eax, eax
    cmp     rsi, [rdi + 8]
    jae     .ret
    mov     rax, [rdi]
    mov     rax, [rax + rsi*8]
.ret:
    ret

; int tbox_vector_set(tbox_vector *v, size_t index, void *item)
tbox_vector_set:
    xor     eax, eax
    cmp     rsi, [rdi + 8]
    jae     .bad
    mov     rcx, [rdi]
    mov     [rcx + rsi*8], rdx
    ret
.bad:
    mov     eax, -1
    ret

; void *tbox_vector_pop(tbox_vector *v)
tbox_vector_pop:
    mov     rax, [rdi + 8]
    test    rax, rax
    jz      .empty
    dec     rax
    mov     [rdi + 8], rax
    mov     rdx, [rdi]
    mov     rax, [rdx + rax*8]
    ret
.empty:
    xor     eax, eax
    ret

; size_t tbox_vector_size(const tbox_vector *v)
tbox_vector_size:
    mov     rax, [rdi + 8]
    ret

; size_t tbox_vector_capacity(const tbox_vector *v)
tbox_vector_capacity:
    mov     rax, [rdi + 16]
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
    sub     rsp, 16
    mov     edi, 24
    call    malloc wrt ..plt
    test    rax, rax
    jz      .fail
    mov     qword [rax + 0], 0
    mov     qword [rax + 8], 0
    mov     qword [rax + 16], 0
    jmp     .done
.fail:
    xor     eax, eax
.done:
    add     rsp, 16
    pop     rbp
    ret

; void tbox_list_exit(tbox_list *l)
tbox_list_exit:
    test    rdi, rdi
    jz      .ret
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13
    sub     rsp, 8
    mov     r12, rdi
    mov     rbx, [rdi]
.loop:
    test    rbx, rbx
    jz      .free_list
    mov     r13, [rbx]
    mov     rdi, rbx
    call    free wrt ..plt
    mov     rbx, r13
    jmp     .loop
.free_list:
    mov     rdi, r12
    call    free wrt ..plt
    add     rsp, 8
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
.ret:
    ret

; int tbox_list_append(tbox_list *l, void *item)
tbox_list_append:
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13
    sub     rsp, 8
    mov     rbx, rdi
    mov     r12, rsi
    mov     edi, 24
    call    malloc wrt ..plt
    test    rax, rax
    jz      .fail
    mov     qword [rax + 0], 0
    mov     rdx, [rbx + 8]
    mov     [rax + 8], rdx
    mov     [rax + 16], r12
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
    add     rsp, 8
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret

; int tbox_list_prepend(tbox_list *l, void *item)
tbox_list_prepend:
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13
    sub     rsp, 8
    mov     rbx, rdi
    mov     r12, rsi
    mov     edi, 24
    call    malloc wrt ..plt
    test    rax, rax
    jz      .fail
    mov     rdx, [rbx + 0]
    mov     [rax + 0], rdx
    mov     qword [rax + 8], 0
    mov     [rax + 16], r12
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
    add     rsp, 8
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret

; void *tbox_list_pop_front(tbox_list *l)
tbox_list_pop_front:
    mov     rax, [rdi + 0]
    test    rax, rax
    jz      .empty
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    sub     rsp, 32
    mov     rbx, rax
    mov     rdx, [rax + 0]
    mov     [rdi + 0], rdx
    test    rdx, rdx
    jz      .was_only
    mov     qword [rdx + 8], 0
    jmp     .fin
.was_only:
    mov     qword [rdi + 8], 0
.fin:
    dec     qword [rdi + 16]
    mov     r12, [rbx + 16]
    mov     rdi, rbx
    call    free wrt ..plt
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
    mov     rax, [rdi + 8]
    test    rax, rax
    jz      .empty
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    sub     rsp, 32
    mov     rbx, rax
    mov     rdx, [rax + 8]
    mov     [rdi + 8], rdx
    test    rdx, rdx
    jz      .was_only
    mov     qword [rdx + 0], 0
    jmp     .fin
.was_only:
    mov     qword [rdi + 0], 0
.fin:
    dec     qword [rdi + 16]
    mov     r12, [rbx + 16]
    mov     rdi, rbx
    call    free wrt ..plt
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
    mov     rax, [rdi + 16]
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
    push    r12
    push    r13
    push    r14
    push    r15
    sub     rsp, 8
    mov     rbx, rdi
    mov     r12, [rbx + 8]
    mov     r13, r12
    shl     r13, 1
    mov     rdi, r13
    mov     esi, 8
    call    calloc wrt ..plt
    test    rax, rax
    jz      .fail
    mov     r14, rax
    mov     r15, [rbx]
    xor     ecx, ecx
.scan:
    cmp     rcx, r12
    jae     .scanned
    mov     rax, [r15 + rcx*8]
.chain:
    test    rax, rax
    jz      .next_bucket
    mov     r10, [rax + 0]
    mov     rdx, [rax + 8]
    mov     r8, r13
    dec     r8
    and     rdx, r8
    mov     r9, [r14 + rdx*8]
    mov     [rax + 0], r9
    mov     [r14 + rdx*8], rax
    mov     rax, r10
    jmp     .chain
.next_bucket:
    inc     rcx
    jmp     .scan
.scanned:
    mov     rdi, r15
    call    free wrt ..plt
    mov     [rbx + 0], r14
    mov     [rbx + 8], r13
    xor     eax, eax
    jmp     .done
.fail:
    mov     eax, -1
.done:
    add     rsp, 8
    pop     r15
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret

; tbox_hashmap *tbox_hashmap_init(size_t initial_cap)
tbox_hashmap_init:
    push    rbp
    mov     rbp, rsp
    push    rbx
    sub     rsp, 24
    mov     rbx, rdi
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
    mov     edi, 24
    call    malloc wrt ..plt
    test    rax, rax
    jz      .fail
    mov     [rsp], rax
    mov     rdi, rbx
    mov     esi, 8
    call    calloc wrt ..plt
    test    rax, rax
    jz      .free_struct
    mov     rdx, [rsp]
    mov     [rdx + 0], rax
    mov     [rdx + 8], rbx
    mov     qword [rdx + 16], 0
    mov     rax, rdx
    jmp     .done
.free_struct:
    mov     rdi, [rsp]
    call    free wrt ..plt
.fail:
    xor     eax, eax
.done:
    add     rsp, 24
    pop     rbx
    pop     rbp
    ret

; void tbox_hashmap_exit(tbox_hashmap *m)
tbox_hashmap_exit:
    test    rdi, rdi
    jz      .ret
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13
    push    r14
    push    r15
    sub     rsp, 8
    mov     rbx, rdi
    mov     r12, [rbx + 0]
    mov     r13, [rbx + 8]
    xor     r14d, r14d
.bucket:
    cmp     r14, r13
    jae     .free_all
    mov     r15, [r12 + r14*8]
.node:
    test    r15, r15
    jz      .next_bucket
    mov     rax, [r15 + 0]
    mov     [rsp], rax
    mov     rdi, [r15 + 16]
    call    free wrt ..plt
    mov     rdi, r15
    call    free wrt ..plt
    mov     r15, [rsp]
    jmp     .node
.next_bucket:
    inc     r14
    jmp     .bucket
.free_all:
    mov     rdi, r12
    call    free wrt ..plt
    mov     rdi, rbx
    call    free wrt ..plt
    add     rsp, 8
    pop     r15
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
.ret:
    ret

; int tbox_hashmap_set(tbox_hashmap *m, const char *key, void *value)
tbox_hashmap_set:
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13
    push    r14
    push    r15
    sub     rsp, 40
    mov     rbx, rdi
    mov     r12, rsi
    mov     r13, rdx

    ; grow when size >= cap - cap/4
    mov     rax, [rbx + 8]
    mov     rdx, rax
    shr     rdx, 2
    sub     rax, rdx
    cmp     [rbx + 16], rax
    jb      .no_grow
    mov     rdi, rbx
    call    hm_grow
    test    eax, eax
    js      .fail
.no_grow:
    mov     rdi, r12
    call    hash_string
    mov     r14, rax
    mov     r15, [rbx + 8]
    dec     r15
    and     r15, rax
    mov     rdx, [rbx + 0]
    mov     rax, [rdx + r15*8]
.check:
    test    rax, rax
    jz      .insert
    mov     [rsp], rax
    mov     rdi, [rax + 16]
    mov     rsi, r12
    call    streq
    mov     rdx, [rsp]
    test    eax, eax
    jnz     .update
    mov     rax, [rdx + 0]
    jmp     .check
.update:
    mov     [rdx + 24], r13
    xor     eax, eax
    jmp     .done

.insert:
    mov     edi, 32
    call    malloc wrt ..plt
    test    rax, rax
    jz      .fail
    mov     [rsp], rax               ; node
    mov     rdi, r12
    call    str_len
    mov     [rsp + 8], rax           ; key length
    lea     rdi, [rax + 1]
    call    malloc wrt ..plt
    test    rax, rax
    jz      .free_node
    mov     [rsp + 16], rax          ; key copy
    mov     rdi, rax
    mov     rsi, r12
    mov     rcx, [rsp + 8]
    inc     rcx
    rep movsb
    mov     rax, [rsp]
    mov     rdx, [rsp + 16]
    mov     [rax + 16], rdx
    mov     [rax + 8], r14
    mov     [rax + 24], r13
    mov     rcx, r15
    mov     rdx, [rbx + 0]
    mov     r8, [rdx + rcx*8]
    mov     [rax + 0], r8
    mov     [rdx + rcx*8], rax
    inc     qword [rbx + 16]
    xor     eax, eax
    jmp     .done
.free_node:
    mov     rdi, [rsp]
    call    free wrt ..plt
.fail:
    mov     eax, -1
.done:
    add     rsp, 40
    pop     r15
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret

; void *tbox_hashmap_get(const tbox_hashmap *m, const char *key)
tbox_hashmap_get:
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13
    sub     rsp, 8
    mov     rbx, rdi
    mov     r12, rsi
    mov     rdi, r12
    call    hash_string
    mov     rdx, [rbx + 8]
    dec     rdx
    and     rax, rdx
    mov     rdx, [rbx + 0]
    mov     r13, [rdx + rax*8]
.loop:
    test    r13, r13
    jz      .miss
    mov     rdi, [r13 + 16]
    mov     rsi, r12
    call    streq
    test    eax, eax
    jnz     .hit
    mov     r13, [r13 + 0]
    jmp     .loop
.hit:
    mov     rax, [r13 + 24]
    jmp     .done
.miss:
    xor     eax, eax
.done:
    add     rsp, 8
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret

; int tbox_hashmap_del(tbox_hashmap *m, const char *key)
tbox_hashmap_del:
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13
    push    r14
    push    r15
    sub     rsp, 8
    mov     rbx, rdi
    mov     r12, rsi
    mov     rdi, r12
    call    hash_string
    mov     r13, [rbx + 8]
    dec     r13
    and     r13, rax
    mov     rdx, [rbx + 0]
    mov     r14, [rdx + r13*8]
    xor     r15d, r15d
.loop:
    test    r14, r14
    jz      .miss
    mov     rdi, [r14 + 16]
    mov     rsi, r12
    call    streq
    test    eax, eax
    jnz     .found
    mov     r15, r14
    mov     r14, [r14 + 0]
    jmp     .loop
.found:
    mov     rax, [r14 + 0]
    test    r15, r15
    jz      .head
    mov     [r15 + 0], rax
    jmp     .unlinked
.head:
    mov     rdx, [rbx + 0]
    mov     [rdx + r13*8], rax
.unlinked:
    mov     rdi, [r14 + 16]
    call    free wrt ..plt
    mov     rdi, r14
    call    free wrt ..plt
    dec     qword [rbx + 16]
    xor     eax, eax
    jmp     .done
.miss:
    mov     eax, -1
.done:
    add     rsp, 8
    pop     r15
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret

; size_t tbox_hashmap_size(const tbox_hashmap *m)
tbox_hashmap_size:
    mov     rax, [rdi + 16]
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
    sub     rsp, 24
    mov     rbx, rdi
    test    rbx, rbx
    jnz     .cap_ok
    mov     ebx, 8
.cap_ok:
    mov     edi, 24
    call    malloc wrt ..plt
    test    rax, rax
    jz      .fail
    mov     [rsp], rax
    mov     rdi, rbx
    shl     rdi, 3
    call    malloc wrt ..plt
    test    rax, rax
    jz      .free_struct
    mov     rdx, [rsp]
    mov     [rdx + 0], rax
    mov     qword [rdx + 8], 0
    mov     [rdx + 16], rbx
    mov     rax, rdx
    jmp     .done
.free_struct:
    mov     rdi, [rsp]
    call    free wrt ..plt
.fail:
    xor     eax, eax
.done:
    add     rsp, 24
    pop     rbx
    pop     rbp
    ret

; void tbox_stack_exit(tbox_stack *s)
tbox_stack_exit:
    test    rdi, rdi
    jz      .ret
    push    rbp
    mov     rbp, rsp
    push    rbx
    sub     rsp, 8
    mov     rbx, rdi
    mov     rdi, [rbx]
    call    free wrt ..plt
    mov     rdi, rbx
    call    free wrt ..plt
    add     rsp, 8
    pop     rbx
    pop     rbp
.ret:
    ret

; int tbox_stack_push(tbox_stack *s, void *item)
tbox_stack_push:
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13
    sub     rsp, 8
    mov     rbx, rdi
    mov     r12, rsi
    mov     rax, [rbx + 8]
    cmp     rax, [rbx + 16]
    jb      .space
    mov     r13, [rbx + 16]
    test    r13, r13
    jnz     .double
    mov     r13d, 8
    jmp     .grow
.double:
    shl     r13, 1
.grow:
    mov     rdi, [rbx]
    mov     rsi, r13
    shl     rsi, 3
    call    realloc wrt ..plt
    test    rax, rax
    jz      .fail
    mov     [rbx], rax
    mov     [rbx + 16], r13
.space:
    mov     rdx, [rbx]
    mov     rax, [rbx + 8]
    mov     [rdx + rax*8], r12
    inc     rax
    mov     [rbx + 8], rax
    xor     eax, eax
    jmp     .done
.fail:
    mov     eax, -1
.done:
    add     rsp, 8
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret

; void *tbox_stack_pop(tbox_stack *s)
tbox_stack_pop:
    mov     rax, [rdi + 8]
    test    rax, rax
    jz      .empty
    dec     rax
    mov     [rdi + 8], rax
    mov     rdx, [rdi]
    mov     rax, [rdx + rax*8]
    ret
.empty:
    xor     eax, eax
    ret

; void *tbox_stack_top(const tbox_stack *s)
tbox_stack_top:
    mov     rax, [rdi + 8]
    test    rax, rax
    jz      .empty
    dec     rax
    mov     rdx, [rdi]
    mov     rax, [rdx + rax*8]
    ret
.empty:
    xor     eax, eax
    ret

; size_t tbox_stack_size(const tbox_stack *s)
tbox_stack_size:
    mov     rax, [rdi + 8]
    ret

; ============================================================================
; queue
;   +0 data, +8 head, +16 tail, +24 size, +32 cap
; ============================================================================

; rdi = requested cap -> rax = power of two >= 8
queue_cap:
    mov     rax, rdi
    cmp     rax, 8
    jae     .round
    mov     eax, 8
.round:
    mov     rdx, 8
.loop:
    cmp     rdx, rax
    jae     .done
    shl     rdx, 1
    jmp     .loop
.done:
    mov     rax, rdx
    ret

; tbox_queue *tbox_queue_init(size_t initial_cap)
tbox_queue_init:
    push    rbp
    mov     rbp, rsp
    push    rbx
    sub     rsp, 24
    call    queue_cap
    mov     rbx, rax
    mov     edi, 40
    call    malloc wrt ..plt
    test    rax, rax
    jz      .fail
    mov     [rsp], rax
    mov     rdi, rbx
    shl     rdi, 3
    call    malloc wrt ..plt
    test    rax, rax
    jz      .free_struct
    mov     rdx, [rsp]
    mov     [rdx + 0], rax
    mov     qword [rdx + 8], 0
    mov     qword [rdx + 16], 0
    mov     qword [rdx + 24], 0
    mov     [rdx + 32], rbx
    mov     rax, rdx
    jmp     .done
.free_struct:
    mov     rdi, [rsp]
    call    free wrt ..plt
.fail:
    xor     eax, eax
.done:
    add     rsp, 24
    pop     rbx
    pop     rbp
    ret

; void tbox_queue_exit(tbox_queue *q)
tbox_queue_exit:
    test    rdi, rdi
    jz      .ret
    push    rbp
    mov     rbp, rsp
    push    rbx
    sub     rsp, 8
    mov     rbx, rdi
    mov     rdi, [rbx]
    call    free wrt ..plt
    mov     rdi, rbx
    call    free wrt ..plt
    add     rsp, 8
    pop     rbx
    pop     rbp
.ret:
    ret

; int tbox_queue_push(tbox_queue *q, void *item)
tbox_queue_push:
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13
    push    r14
    push    r15
    sub     rsp, 8
    mov     rbx, rdi
    mov     r12, rsi
    mov     rax, [rbx + 24]
    cmp     rax, [rbx + 32]
    jb      .space

    mov     r13, [rbx + 32]
    shl     r13, 1
    mov     rdi, r13
    shl     rdi, 3
    call    malloc wrt ..plt
    test    rax, rax
    jz      .fail
    mov     r14, rax                ; new data
    mov     rcx, [rbx + 24]         ; size
    xor     r15d, r15d              ; i
    mov     r8, [rbx + 8]           ; head
    mov     r9, [rbx + 0]           ; old data
    mov     r10, [rbx + 32]         ; old cap
    dec     r10                     ; mask
.copy:
    cmp     r15, rcx
    jae     .copied
    mov     r11, r8
    add     r11, r15
    and     r11, r10
    mov     r11, [r9 + r11*8]
    mov     [r14 + r15*8], r11
    inc     r15
    jmp     .copy
.copied:
    mov     rdi, r9
    call    free wrt ..plt
    mov     [rbx + 0], r14
    mov     qword [rbx + 8], 0
    mov     rax, [rbx + 24]
    mov     [rbx + 16], rax         ; tail = size
    mov     [rbx + 32], r13
.space:
    mov     rax, [rbx + 16]         ; tail
    mov     rdx, [rbx + 0]
    mov     [rdx + rax*8], r12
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
    add     rsp, 8
    pop     r15
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret

; void *tbox_queue_pop(tbox_queue *q)
tbox_queue_pop:
    mov     rax, [rdi + 24]
    test    rax, rax
    jz      .empty
    mov     rdx, [rdi + 0]
    mov     r8, [rdi + 8]
    mov     r9, [rdx + r8*8]
    inc     r8
    mov     rdx, [rdi + 32]
    dec     rdx
    and     r8, rdx
    mov     [rdi + 8], r8
    dec     qword [rdi + 24]
    mov     rax, r9
    ret
.empty:
    xor     eax, eax
    ret

; void *tbox_queue_front(const tbox_queue *q)
tbox_queue_front:
    mov     rax, [rdi + 24]
    test    rax, rax
    jz      .empty
    mov     rdx, [rdi + 0]
    mov     rax, [rdi + 8]
    mov     rax, [rdx + rax*8]
    ret
.empty:
    xor     eax, eax
    ret

; size_t tbox_queue_size(const tbox_queue *q)
tbox_queue_size:
    mov     rax, [rdi + 24]
    ret

section .note.GNU-stack noalloc noexec nowrite progbits
