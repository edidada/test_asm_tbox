; ============================================================================
; tbox.asm - tbox-style containers implemented in MASM (Win64, Microsoft x64 ABI)
;
; Containers: vector, list, hashmap, stack, queue
; All items are void * and are not owned by the container.
;
; Build:
;   ml64 /c /Fo build\tbox.obj src\tbox.asm
; ============================================================================

option casemap:none

EXTERN malloc:PROC
EXTERN calloc:PROC
EXTERN realloc:PROC
EXTERN free:PROC

PUBLIC tbox_vector_init
PUBLIC tbox_vector_exit
PUBLIC tbox_vector_append
PUBLIC tbox_vector_get
PUBLIC tbox_vector_set
PUBLIC tbox_vector_pop
PUBLIC tbox_vector_size
PUBLIC tbox_vector_capacity

PUBLIC tbox_list_init
PUBLIC tbox_list_exit
PUBLIC tbox_list_append
PUBLIC tbox_list_prepend
PUBLIC tbox_list_pop_front
PUBLIC tbox_list_pop_back
PUBLIC tbox_list_size

PUBLIC tbox_hashmap_init
PUBLIC tbox_hashmap_exit
PUBLIC tbox_hashmap_set
PUBLIC tbox_hashmap_get
PUBLIC tbox_hashmap_del
PUBLIC tbox_hashmap_size

PUBLIC tbox_stack_init
PUBLIC tbox_stack_exit
PUBLIC tbox_stack_push
PUBLIC tbox_stack_pop
PUBLIC tbox_stack_top
PUBLIC tbox_stack_size

PUBLIC tbox_queue_init
PUBLIC tbox_queue_exit
PUBLIC tbox_queue_push
PUBLIC tbox_queue_pop
PUBLIC tbox_queue_front
PUBLIC tbox_queue_size

.code

; ============================================================================
; internal leaf helpers
; ============================================================================

; rcx = C string -> rax = FNV-1a 64-bit hash
hash_string PROC
    mov     rax, 0cbf29ce484222325h
    mov     r8, 0100000001b3h
    movzx   edx, byte ptr [rcx]
hs_loop:
    test    dl, dl
    jz      hs_done
    xor     rax, rdx
    imul    rax, r8
    inc     rcx
    movzx   edx, byte ptr [rcx]
    jmp     hs_loop
hs_done:
    ret
hash_string ENDP

; rcx = C string -> rax = length
str_len PROC
    xor     eax, eax
sl_loop:
    cmp     byte ptr [rcx + rax], 0
    je      sl_done
    inc     rax
    jmp     sl_loop
sl_done:
    ret
str_len ENDP

; rcx, rdx = C strings -> rax = 1 if equal, else 0
streq PROC
    mov     al, byte ptr [rcx]
    mov     r8b, byte ptr [rdx]
seq_loop:
    cmp     al, r8b
    jne     seq_no
    test    al, al
    jz      seq_yes
    inc     rcx
    inc     rdx
    mov     al, byte ptr [rcx]
    mov     r8b, byte ptr [rdx]
    jmp     seq_loop
seq_yes:
    mov     eax, 1
    ret
seq_no:
    xor     eax, eax
    ret
streq ENDP

; ============================================================================
; vector
;   +0 data, +8 size, +16 cap
; ============================================================================

; tbox_vector *tbox_vector_init(size_t initial_cap)
tbox_vector_init PROC
    push    rbp
    mov     rbp, rsp
    push    rbx
    sub     rsp, 40                 ; shadow 32 + 8 local
    mov     rbx, rcx
    test    rbx, rbx
    jnz     vi_cap_ok
    mov     ebx, 8
vi_cap_ok:
    mov     ecx, 24
    call    malloc
    test    rax, rax
    jz      vi_fail
    mov     qword ptr [rsp + 32], rax
    mov     rcx, rbx
    shl     rcx, 3
    call    malloc
    test    rax, rax
    jz      vi_free_struct
    mov     rdx, qword ptr [rsp + 32]
    mov     qword ptr [rdx + 0], rax
    mov     qword ptr [rdx + 8], 0
    mov     qword ptr [rdx + 16], rbx
    mov     rax, rdx
    jmp     vi_done
vi_free_struct:
    mov     rcx, qword ptr [rsp + 32]
    call    free
vi_fail:
    xor     eax, eax
vi_done:
    add     rsp, 40
    pop     rbx
    pop     rbp
    ret
tbox_vector_init ENDP

; void tbox_vector_exit(tbox_vector *v)
tbox_vector_exit PROC
    test    rcx, rcx
    jz      vx_ret
    push    rbp
    mov     rbp, rsp
    push    rbx
    sub     rsp, 40
    mov     rbx, rcx
    mov     rcx, qword ptr [rbx]
    call    free
    mov     rcx, rbx
    call    free
    add     rsp, 40
    pop     rbx
    pop     rbp
vx_ret:
    ret
tbox_vector_exit ENDP

; int tbox_vector_append(tbox_vector *v, void *item)
tbox_vector_append PROC
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    rsi
    push    rdi
    push    r12
    sub     rsp, 32
    mov     rbx, rcx
    mov     rsi, rdx
    mov     rax, qword ptr [rbx + 8]
    cmp     rax, qword ptr [rbx + 16]
    jb      va_space
    mov     r12, qword ptr [rbx + 16]
    test    r12, r12
    jnz     va_double
    mov     r12, 8
    jmp     va_grow
va_double:
    shl     r12, 1
va_grow:
    mov     rcx, qword ptr [rbx]
    mov     rdx, r12
    shl     rdx, 3
    call    realloc
    test    rax, rax
    jz      va_fail
    mov     qword ptr [rbx], rax
    mov     qword ptr [rbx + 16], r12
va_space:
    mov     rdx, qword ptr [rbx]
    mov     rax, qword ptr [rbx + 8]
    mov     qword ptr [rdx + rax*8], rsi
    inc     rax
    mov     qword ptr [rbx + 8], rax
    xor     eax, eax
    jmp     va_done
va_fail:
    mov     eax, -1
va_done:
    add     rsp, 32
    pop     r12
    pop     rdi
    pop     rsi
    pop     rbx
    pop     rbp
    ret
tbox_vector_append ENDP

; void *tbox_vector_get(const tbox_vector *v, size_t index)
tbox_vector_get PROC
    xor     eax, eax
    cmp     rdx, qword ptr [rcx + 8]
    jae     vg_ret
    mov     rax, qword ptr [rcx]
    mov     rax, qword ptr [rax + rdx*8]
vg_ret:
    ret
tbox_vector_get ENDP

; int tbox_vector_set(tbox_vector *v, size_t index, void *item)
tbox_vector_set PROC
    xor     eax, eax
    cmp     rdx, qword ptr [rcx + 8]
    jae     vs_bad
    mov     r9, qword ptr [rcx]
    mov     qword ptr [r9 + rdx*8], r8
    ret
vs_bad:
    mov     eax, -1
    ret
tbox_vector_set ENDP

; void *tbox_vector_pop(tbox_vector *v)
tbox_vector_pop PROC
    mov     rax, qword ptr [rcx + 8]
    test    rax, rax
    jz      vp_empty
    dec     rax
    mov     qword ptr [rcx + 8], rax
    mov     rdx, qword ptr [rcx]
    mov     rax, qword ptr [rdx + rax*8]
    ret
vp_empty:
    xor     eax, eax
    ret
tbox_vector_pop ENDP

; size_t tbox_vector_size(const tbox_vector *v)
tbox_vector_size PROC
    mov     rax, qword ptr [rcx + 8]
    ret
tbox_vector_size ENDP

; size_t tbox_vector_capacity(const tbox_vector *v)
tbox_vector_capacity PROC
    mov     rax, qword ptr [rcx + 16]
    ret
tbox_vector_capacity ENDP

; ============================================================================
; list
;   list: +0 head, +8 tail, +16 size
;   node: +0 next, +8 prev, +16 data
; ============================================================================

; tbox_list *tbox_list_init(void)
tbox_list_init PROC
    push    rbp
    mov     rbp, rsp
    sub     rsp, 32
    mov     ecx, 24
    call    malloc
    test    rax, rax
    jz      li_fail
    mov     qword ptr [rax + 0], 0
    mov     qword ptr [rax + 8], 0
    mov     qword ptr [rax + 16], 0
    jmp     li_done
li_fail:
    xor     eax, eax
li_done:
    add     rsp, 32
    pop     rbp
    ret
tbox_list_init ENDP

; void tbox_list_exit(tbox_list *l)
tbox_list_exit PROC
    test    rcx, rcx
    jz      lx_ret
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    rsi
    sub     rsp, 48
    mov     qword ptr [rsp + 32], rcx
    mov     rbx, qword ptr [rcx]
lx_loop:
    test    rbx, rbx
    jz      lx_free_list
    mov     rsi, qword ptr [rbx]
    mov     rcx, rbx
    call    free
    mov     rbx, rsi
    jmp     lx_loop
lx_free_list:
    mov     rcx, qword ptr [rsp + 32]
    call    free
    add     rsp, 48
    pop     rsi
    pop     rbx
    pop     rbp
lx_ret:
    ret
tbox_list_exit ENDP

; int tbox_list_append(tbox_list *l, void *item)
tbox_list_append PROC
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
    jz      la_fail
    mov     qword ptr [rax + 0], 0
    mov     rdx, qword ptr [rbx + 8]
    mov     qword ptr [rax + 8], rdx
    mov     qword ptr [rax + 16], rsi
    test    rdx, rdx
    jz      la_first
    mov     qword ptr [rdx + 0], rax
    jmp     la_set_tail
la_first:
    mov     qword ptr [rbx + 0], rax
la_set_tail:
    mov     qword ptr [rbx + 8], rax
    inc     qword ptr [rbx + 16]
    xor     eax, eax
    jmp     la_done
la_fail:
    mov     eax, -1
la_done:
    add     rsp, 32
    pop     rsi
    pop     rbx
    pop     rbp
    ret
tbox_list_append ENDP

; int tbox_list_prepend(tbox_list *l, void *item)
tbox_list_prepend PROC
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
    jz      lp_fail
    mov     rdx, qword ptr [rbx + 0]
    mov     qword ptr [rax + 0], rdx
    mov     qword ptr [rax + 8], 0
    mov     qword ptr [rax + 16], rsi
    test    rdx, rdx
    jz      lp_first
    mov     qword ptr [rdx + 8], rax
    jmp     lp_set_head
lp_first:
    mov     qword ptr [rbx + 8], rax
lp_set_head:
    mov     qword ptr [rbx + 0], rax
    inc     qword ptr [rbx + 16]
    xor     eax, eax
    jmp     lp_done
lp_fail:
    mov     eax, -1
lp_done:
    add     rsp, 32
    pop     rsi
    pop     rbx
    pop     rbp
    ret
tbox_list_prepend ENDP

; void *tbox_list_pop_front(tbox_list *l)
tbox_list_pop_front PROC
    mov     rax, qword ptr [rcx + 0]
    test    rax, rax
    jz      lpf_empty
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    sub     rsp, 32
    mov     rbx, rax
    mov     rdx, qword ptr [rax + 0]
    mov     qword ptr [rcx + 0], rdx
    test    rdx, rdx
    jz      lpf_was_only
    mov     qword ptr [rdx + 8], 0
    jmp     lpf_fin
lpf_was_only:
    mov     qword ptr [rcx + 8], 0
lpf_fin:
    dec     qword ptr [rcx + 16]
    mov     r12, qword ptr [rbx + 16]
    mov     rcx, rbx
    call    free
    mov     rax, r12
    add     rsp, 32
    pop     r12
    pop     rbx
    pop     rbp
    ret
lpf_empty:
    xor     eax, eax
    ret
tbox_list_pop_front ENDP

; void *tbox_list_pop_back(tbox_list *l)
tbox_list_pop_back PROC
    mov     rax, qword ptr [rcx + 8]
    test    rax, rax
    jz      lpb_empty
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    sub     rsp, 32
    mov     rbx, rax
    mov     rdx, qword ptr [rax + 8]
    mov     qword ptr [rcx + 8], rdx
    test    rdx, rdx
    jz      lpb_was_only
    mov     qword ptr [rdx + 0], 0
    jmp     lpb_fin
lpb_was_only:
    mov     qword ptr [rcx + 0], 0
lpb_fin:
    dec     qword ptr [rcx + 16]
    mov     r12, qword ptr [rbx + 16]
    mov     rcx, rbx
    call    free
    mov     rax, r12
    add     rsp, 32
    pop     r12
    pop     rbx
    pop     rbp
    ret
lpb_empty:
    xor     eax, eax
    ret
tbox_list_pop_back ENDP

; size_t tbox_list_size(const tbox_list *l)
tbox_list_size PROC
    mov     rax, qword ptr [rcx + 16]
    ret
tbox_list_size ENDP

; ============================================================================
; hashmap
;   map:  +0 buckets, +8 cap, +16 size
;   node: +0 next, +8 hash, +16 key, +24 value
; ============================================================================

; internal: int hm_grow(tbox_hashmap *m)
hm_grow PROC
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    rsi
    push    rdi
    push    r12
    push    r13
    sub     rsp, 40
    mov     rbx, rcx
    mov     r12, qword ptr [rbx + 8]
    mov     r13, r12
    shl     r13, 1
    mov     rcx, r13
    mov     edx, 8
    call    calloc
    test    rax, rax
    jz      hmg_fail
    mov     rdi, rax
    mov     rsi, qword ptr [rbx]
    xor     ecx, ecx
hmg_scan:
    cmp     rcx, r12
    jae     hmg_scanned
    mov     rax, qword ptr [rsi + rcx*8]
hmg_chain:
    test    rax, rax
    jz      hmg_next_bucket
    mov     r10, qword ptr [rax + 0]
    mov     rdx, qword ptr [rax + 8]
    mov     r8, r13
    dec     r8
    and     rdx, r8
    mov     r9, qword ptr [rdi + rdx*8]
    mov     qword ptr [rax + 0], r9
    mov     qword ptr [rdi + rdx*8], rax
    mov     rax, r10
    jmp     hmg_chain
hmg_next_bucket:
    inc     rcx
    jmp     hmg_scan
hmg_scanned:
    mov     rcx, rsi
    call    free
    mov     qword ptr [rbx + 0], rdi
    mov     qword ptr [rbx + 8], r13
    xor     eax, eax
    jmp     hmg_done
hmg_fail:
    mov     eax, -1
hmg_done:
    add     rsp, 40
    pop     r13
    pop     r12
    pop     rdi
    pop     rsi
    pop     rbx
    pop     rbp
    ret
hm_grow ENDP

; tbox_hashmap *tbox_hashmap_init(size_t initial_cap)
tbox_hashmap_init PROC
    push    rbp
    mov     rbp, rsp
    push    rbx
    sub     rsp, 40
    mov     rbx, rcx
    cmp     rbx, 16
    jae     hmi_round
    mov     ebx, 16
hmi_round:
    mov     rax, 16
hmi_round_loop:
    cmp     rax, rbx
    jae     hmi_rounded
    shl     rax, 1
    jmp     hmi_round_loop
hmi_rounded:
    mov     rbx, rax
    mov     ecx, 24
    call    malloc
    test    rax, rax
    jz      hmi_fail
    mov     qword ptr [rsp + 32], rax
    mov     rcx, rbx
    mov     edx, 8
    call    calloc
    test    rax, rax
    jz      hmi_free_struct
    mov     rdx, qword ptr [rsp + 32]
    mov     qword ptr [rdx + 0], rax
    mov     qword ptr [rdx + 8], rbx
    mov     qword ptr [rdx + 16], 0
    mov     rax, rdx
    jmp     hmi_done
hmi_free_struct:
    mov     rcx, qword ptr [rsp + 32]
    call    free
hmi_fail:
    xor     eax, eax
hmi_done:
    add     rsp, 40
    pop     rbx
    pop     rbp
    ret
tbox_hashmap_init ENDP

; void tbox_hashmap_exit(tbox_hashmap *m)
tbox_hashmap_exit PROC
    test    rcx, rcx
    jz      hmx_ret
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    rsi
    push    rdi
    push    r12
    push    r13
    sub     rsp, 72                 ; shadow 32 + locals, 16-byte aligned
    mov     rbx, rcx
    mov     rsi, qword ptr [rbx + 0]
    mov     r12, qword ptr [rbx + 8]
    xor     r13d, r13d
hmx_bucket:
    cmp     r13, r12
    jae     hmx_free_all
    mov     rdi, qword ptr [rsi + r13*8]
hmx_node:
    test    rdi, rdi
    jz      hmx_next_bucket
    mov     rax, qword ptr [rdi + 0]
    mov     qword ptr [rsp + 32], rax
    mov     rcx, qword ptr [rdi + 16]
    call    free
    mov     rcx, rdi
    call    free
    mov     rdi, qword ptr [rsp + 32]
    jmp     hmx_node
hmx_next_bucket:
    inc     r13
    jmp     hmx_bucket
hmx_free_all:
    mov     rcx, rsi
    call    free
    mov     rcx, rbx
    call    free
    add     rsp, 72
    pop     r13
    pop     r12
    pop     rdi
    pop     rsi
    pop     rbx
    pop     rbp
hmx_ret:
    ret
tbox_hashmap_exit ENDP

; int tbox_hashmap_set(tbox_hashmap *m, const char *key, void *value)
tbox_hashmap_set PROC
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    rsi
    push    rdi
    push    r12
    push    r13
    sub     rsp, 72                 ; shadow 32 + locals, 16-byte aligned
    mov     rbx, rcx
    mov     rsi, rdx
    mov     rdi, r8

    ; grow when size >= cap - cap/4
    mov     rax, qword ptr [rbx + 8]
    mov     rdx, rax
    shr     rdx, 2
    sub     rax, rdx
    cmp     qword ptr [rbx + 16], rax
    jb      hms_no_grow
    mov     rcx, rbx
    call    hm_grow
    test    eax, eax
    js      hms_fail
hms_no_grow:
    mov     rcx, rsi
    call    hash_string
    mov     r12, rax
    mov     r13, qword ptr [rbx + 8]
    dec     r13
    and     r13, rax
    mov     qword ptr [rsp + 48], r13
    mov     rdx, qword ptr [rbx + 0]
    mov     rax, qword ptr [rdx + r13*8]
hms_check:
    test    rax, rax
    jz      hms_insert
    mov     qword ptr [rsp + 32], rax
    mov     rcx, qword ptr [rax + 16]
    mov     rdx, rsi
    call    streq
    mov     rdx, qword ptr [rsp + 32]
    test    eax, eax
    jnz     hms_update
    mov     rax, qword ptr [rdx + 0]
    jmp     hms_check
hms_update:
    mov     qword ptr [rdx + 24], rdi
    xor     eax, eax
    jmp     hms_done

hms_insert:
    mov     ecx, 32
    call    malloc
    test    rax, rax
    jz      hms_fail
    mov     qword ptr [rsp + 32], rax
    mov     rcx, rsi
    call    str_len
    mov     r13, rax
    lea     rcx, [rax + 1]
    call    malloc
    test    rax, rax
    jz      hms_free_node
    mov     qword ptr [rsp + 40], rax
    mov     rcx, rax
    mov     rdx, rsi
    lea     r8, [r13 + 1]
hms_copy_key:
    test    r8, r8
    jz      hms_copied
    mov     al, byte ptr [rdx]
    mov     byte ptr [rcx], al
    inc     rdx
    inc     rcx
    dec     r8
    jmp     hms_copy_key
hms_copied:
    mov     rax, qword ptr [rsp + 32]
    mov     rdx, qword ptr [rsp + 40]
    mov     qword ptr [rax + 16], rdx
    mov     qword ptr [rax + 8], r12
    mov     qword ptr [rax + 24], rdi
    mov     rcx, qword ptr [rsp + 48]
    mov     rdx, qword ptr [rbx + 0]
    mov     r8, qword ptr [rdx + rcx*8]
    mov     qword ptr [rax + 0], r8
    mov     qword ptr [rdx + rcx*8], rax
    inc     qword ptr [rbx + 16]
    xor     eax, eax
    jmp     hms_done
hms_free_node:
    mov     rcx, qword ptr [rsp + 32]
    call    free
hms_fail:
    mov     eax, -1
hms_done:
    add     rsp, 72
    pop     r13
    pop     r12
    pop     rdi
    pop     rsi
    pop     rbx
    pop     rbp
    ret
tbox_hashmap_set ENDP

; void *tbox_hashmap_get(const tbox_hashmap *m, const char *key)
tbox_hashmap_get PROC
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    rsi
    push    rdi
    sub     rsp, 40
    mov     rbx, rcx
    mov     rsi, rdx
    mov     rcx, rsi
    call    hash_string
    mov     rdx, qword ptr [rbx + 8]
    dec     rdx
    and     rax, rdx
    mov     rdx, qword ptr [rbx + 0]
    mov     rdi, qword ptr [rdx + rax*8]
hmg_get_loop:
    test    rdi, rdi
    jz      hmg_get_miss
    mov     rcx, qword ptr [rdi + 16]
    mov     rdx, rsi
    call    streq
    test    eax, eax
    jnz     hmg_get_hit
    mov     rdi, qword ptr [rdi + 0]
    jmp     hmg_get_loop
hmg_get_hit:
    mov     rax, qword ptr [rdi + 24]
    jmp     hmg_get_done
hmg_get_miss:
    xor     eax, eax
hmg_get_done:
    add     rsp, 40
    pop     rdi
    pop     rsi
    pop     rbx
    pop     rbp
    ret
tbox_hashmap_get ENDP

; int tbox_hashmap_del(tbox_hashmap *m, const char *key)
tbox_hashmap_del PROC
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    rsi
    push    rdi
    push    r12
    push    r13
    sub     rsp, 72                 ; shadow 32 + locals, 16-byte aligned
    mov     rbx, rcx
    mov     rsi, rdx
    mov     rcx, rsi
    call    hash_string
    mov     r13, qword ptr [rbx + 8]
    dec     r13
    and     r13, rax
    mov     rdx, qword ptr [rbx + 0]
    mov     rdi, qword ptr [rdx + r13*8]
    xor     r12d, r12d
hmd_loop:
    test    rdi, rdi
    jz      hmd_miss
    mov     rcx, qword ptr [rdi + 16]
    mov     rdx, rsi
    call    streq
    test    eax, eax
    jnz     hmd_found
    mov     r12, rdi
    mov     rdi, qword ptr [rdi + 0]
    jmp     hmd_loop
hmd_found:
    mov     rax, qword ptr [rdi + 0]
    test    r12, r12
    jz      hmd_head
    mov     qword ptr [r12 + 0], rax
    jmp     hmd_unlinked
hmd_head:
    mov     rdx, qword ptr [rbx + 0]
    mov     qword ptr [rdx + r13*8], rax
hmd_unlinked:
    mov     rcx, qword ptr [rdi + 16]
    call    free
    mov     rcx, rdi
    call    free
    dec     qword ptr [rbx + 16]
    xor     eax, eax
    jmp     hmd_done
hmd_miss:
    mov     eax, -1
hmd_done:
    add     rsp, 72
    pop     r13
    pop     r12
    pop     rdi
    pop     rsi
    pop     rbx
    pop     rbp
    ret
tbox_hashmap_del ENDP

; size_t tbox_hashmap_size(const tbox_hashmap *m)
tbox_hashmap_size PROC
    mov     rax, qword ptr [rcx + 16]
    ret
tbox_hashmap_size ENDP

; ============================================================================
; stack
;   +0 data, +8 size, +16 cap
; ============================================================================

; tbox_stack *tbox_stack_init(size_t initial_cap)
tbox_stack_init PROC
    push    rbp
    mov     rbp, rsp
    push    rbx
    sub     rsp, 40
    mov     rbx, rcx
    test    rbx, rbx
    jnz     si_cap_ok
    mov     ebx, 8
si_cap_ok:
    mov     ecx, 24
    call    malloc
    test    rax, rax
    jz      si_fail
    mov     qword ptr [rsp + 32], rax
    mov     rcx, rbx
    shl     rcx, 3
    call    malloc
    test    rax, rax
    jz      si_free_struct
    mov     rdx, qword ptr [rsp + 32]
    mov     qword ptr [rdx + 0], rax
    mov     qword ptr [rdx + 8], 0
    mov     qword ptr [rdx + 16], rbx
    mov     rax, rdx
    jmp     si_done
si_free_struct:
    mov     rcx, qword ptr [rsp + 32]
    call    free
si_fail:
    xor     eax, eax
si_done:
    add     rsp, 40
    pop     rbx
    pop     rbp
    ret
tbox_stack_init ENDP

; void tbox_stack_exit(tbox_stack *s)
tbox_stack_exit PROC
    test    rcx, rcx
    jz      sx_ret
    push    rbp
    mov     rbp, rsp
    push    rbx
    sub     rsp, 40
    mov     rbx, rcx
    mov     rcx, qword ptr [rbx]
    call    free
    mov     rcx, rbx
    call    free
    add     rsp, 40
    pop     rbx
    pop     rbp
sx_ret:
    ret
tbox_stack_exit ENDP

; int tbox_stack_push(tbox_stack *s, void *item)
tbox_stack_push PROC
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    rsi
    push    rdi
    push    r12
    sub     rsp, 32
    mov     rbx, rcx
    mov     rsi, rdx
    mov     rax, qword ptr [rbx + 8]
    cmp     rax, qword ptr [rbx + 16]
    jb      sp_space
    mov     r12, qword ptr [rbx + 16]
    test    r12, r12
    jnz     sp_double
    mov     r12, 8
    jmp     sp_grow
sp_double:
    shl     r12, 1
sp_grow:
    mov     rcx, qword ptr [rbx]
    mov     rdx, r12
    shl     rdx, 3
    call    realloc
    test    rax, rax
    jz      sp_fail
    mov     qword ptr [rbx], rax
    mov     qword ptr [rbx + 16], r12
sp_space:
    mov     rdx, qword ptr [rbx]
    mov     rax, qword ptr [rbx + 8]
    mov     qword ptr [rdx + rax*8], rsi
    inc     rax
    mov     qword ptr [rbx + 8], rax
    xor     eax, eax
    jmp     sp_done
sp_fail:
    mov     eax, -1
sp_done:
    add     rsp, 32
    pop     r12
    pop     rdi
    pop     rsi
    pop     rbx
    pop     rbp
    ret
tbox_stack_push ENDP

; void *tbox_stack_pop(tbox_stack *s)
tbox_stack_pop PROC
    mov     rax, qword ptr [rcx + 8]
    test    rax, rax
    jz      sp_pop_empty
    dec     rax
    mov     qword ptr [rcx + 8], rax
    mov     rdx, qword ptr [rcx]
    mov     rax, qword ptr [rdx + rax*8]
    ret
sp_pop_empty:
    xor     eax, eax
    ret
tbox_stack_pop ENDP

; void *tbox_stack_top(const tbox_stack *s)
tbox_stack_top PROC
    mov     rax, qword ptr [rcx + 8]
    test    rax, rax
    jz      st_empty
    dec     rax
    mov     rdx, qword ptr [rcx]
    mov     rax, qword ptr [rdx + rax*8]
    ret
st_empty:
    xor     eax, eax
    ret
tbox_stack_top ENDP

; size_t tbox_stack_size(const tbox_stack *s)
tbox_stack_size PROC
    mov     rax, qword ptr [rcx + 8]
    ret
tbox_stack_size ENDP

; ============================================================================
; queue
;   +0 data, +8 head, +16 tail, +24 size, +32 cap
; ============================================================================

; round rbx up to a power of two >= 8
queue_cap PROC
    cmp     rbx, 8
    jae     qc_round
    mov     ebx, 8
qc_round:
    mov     rax, 8
qc_loop:
    cmp     rax, rbx
    jae     qc_done
    shl     rax, 1
    jmp     qc_loop
qc_done:
    mov     rbx, rax
    ret
queue_cap ENDP

; tbox_queue *tbox_queue_init(size_t initial_cap)
tbox_queue_init PROC
    push    rbp
    mov     rbp, rsp
    push    rbx
    sub     rsp, 40
    mov     rbx, rcx
    call    queue_cap
    mov     ecx, 40
    call    malloc
    test    rax, rax
    jz      qi_fail
    mov     qword ptr [rsp + 32], rax
    mov     rcx, rbx
    shl     rcx, 3
    call    malloc
    test    rax, rax
    jz      qi_free_struct
    mov     rdx, qword ptr [rsp + 32]
    mov     qword ptr [rdx + 0], rax
    mov     qword ptr [rdx + 8], 0
    mov     qword ptr [rdx + 16], 0
    mov     qword ptr [rdx + 24], 0
    mov     qword ptr [rdx + 32], rbx
    mov     rax, rdx
    jmp     qi_done
qi_free_struct:
    mov     rcx, qword ptr [rsp + 32]
    call    free
qi_fail:
    xor     eax, eax
qi_done:
    add     rsp, 40
    pop     rbx
    pop     rbp
    ret
tbox_queue_init ENDP

; void tbox_queue_exit(tbox_queue *q)
tbox_queue_exit PROC
    test    rcx, rcx
    jz      qx_ret
    push    rbp
    mov     rbp, rsp
    push    rbx
    sub     rsp, 40
    mov     rbx, rcx
    mov     rcx, qword ptr [rbx]
    call    free
    mov     rcx, rbx
    call    free
    add     rsp, 40
    pop     rbx
    pop     rbp
qx_ret:
    ret
tbox_queue_exit ENDP

; int tbox_queue_push(tbox_queue *q, void *item)
tbox_queue_push PROC
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    rsi
    push    rdi
    push    r12
    push    r13
    sub     rsp, 56                 ; shadow 32 + padding, 16-byte aligned
    mov     rbx, rcx
    mov     rsi, rdx
    mov     rax, qword ptr [rbx + 24]
    cmp     rax, qword ptr [rbx + 32]
    jb      qp_space

    mov     r12, qword ptr [rbx + 32]
    shl     r12, 1
    mov     rcx, r12
    shl     rcx, 3
    call    malloc
    test    rax, rax
    jz      qp_fail
    mov     r13, rax
    mov     rcx, qword ptr [rbx + 24]   ; size
    xor     edx, edx                    ; i
    mov     r8, qword ptr [rbx + 8]     ; head
    mov     r9, qword ptr [rbx + 0]     ; old data
    mov     r10, qword ptr [rbx + 32]   ; old cap
    dec     r10                         ; mask
qp_copy:
    cmp     rdx, rcx
    jae     qp_copied
    mov     r11, r8
    add     r11, rdx
    and     r11, r10
    mov     r11, qword ptr [r9 + r11*8]
    mov     qword ptr [r13 + rdx*8], r11
    inc     rdx
    jmp     qp_copy
qp_copied:
    mov     rcx, r9
    call    free
    mov     qword ptr [rbx + 0], r13
    mov     qword ptr [rbx + 8], 0
    mov     rax, qword ptr [rbx + 24]
    mov     qword ptr [rbx + 16], rax   ; tail = size
    mov     qword ptr [rbx + 32], r12
qp_space:
    mov     rax, qword ptr [rbx + 16]   ; tail
    mov     rdx, qword ptr [rbx + 0]
    mov     qword ptr [rdx + rax*8], rsi
    inc     rax
    mov     rdx, qword ptr [rbx + 32]
    dec     rdx
    and     rax, rdx
    mov     qword ptr [rbx + 16], rax
    inc     qword ptr [rbx + 24]
    xor     eax, eax
    jmp     qp_done
qp_fail:
    mov     eax, -1
qp_done:
    add     rsp, 56
    pop     r13
    pop     r12
    pop     rdi
    pop     rsi
    pop     rbx
    pop     rbp
    ret
tbox_queue_push ENDP

; void *tbox_queue_pop(tbox_queue *q)
tbox_queue_pop PROC
    mov     rax, qword ptr [rcx + 24]
    test    rax, rax
    jz      qpop_empty
    mov     rdx, qword ptr [rcx + 0]
    mov     r8, qword ptr [rcx + 8]
    mov     r9, qword ptr [rdx + r8*8]
    inc     r8
    mov     rdx, qword ptr [rcx + 32]
    dec     rdx
    and     r8, rdx
    mov     qword ptr [rcx + 8], r8
    dec     qword ptr [rcx + 24]
    mov     rax, r9
    ret
qpop_empty:
    xor     eax, eax
    ret
tbox_queue_pop ENDP

; void *tbox_queue_front(const tbox_queue *q)
tbox_queue_front PROC
    mov     rax, qword ptr [rcx + 24]
    test    rax, rax
    jz      qf_empty
    mov     rdx, qword ptr [rcx + 0]
    mov     rax, qword ptr [rcx + 8]
    mov     rax, qword ptr [rdx + rax*8]
    ret
qf_empty:
    xor     eax, eax
    ret
tbox_queue_front ENDP

; size_t tbox_queue_size(const tbox_queue *q)
tbox_queue_size PROC
    mov     rax, qword ptr [rcx + 24]
    ret
tbox_queue_size ENDP

END
