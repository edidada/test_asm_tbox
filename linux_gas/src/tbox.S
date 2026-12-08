# ============================================================================
# tbox.S - tbox-style containers in GNU as (AT&T syntax), Linux x86-64
#          System V AMD64 ABI
#
# Containers: vector, list, hashmap, stack, queue
# All items are void * and are not owned by the container.
#
# Internal layouts (bytes):
#   vector : +0 data, +8 size, +16 cap
#   list   : +0 head, +8 tail, +16 size
#   node   : +0 next, +8 prev, +16 data
#   hashmap: +0 buckets, +8 cap, +16 size
#   hmnode : +0 next, +8 hash, +16 key, +24 value        (32 bytes)
#   stack  : +0 data, +8 size, +16 cap
#   queue  : +0 data, +8 head, +16 tail, +24 size, +32 cap
# ============================================================================

    .text

# ============================================================================
# internal leaf helpers
# ============================================================================

# %rdi = C string -> %rax = FNV-1a 64-bit hash
    .type hash_string, @function
hash_string:
    movabsq $0xcbf29ce484222325, %rax
    movabsq $0x100000001b3, %r8
    movzbl  (%rdi), %edx
.Lhash_loop:
    testb   %dl, %dl
    jz      .Lhash_done
    xorq    %rdx, %rax
    imulq   %r8, %rax
    incq    %rdi
    movzbl  (%rdi), %edx
    jmp     .Lhash_loop
.Lhash_done:
    ret
    .size hash_string, .-hash_string

# %rdi = C string -> %rax = length
    .type str_len, @function
str_len:
    xorl    %eax, %eax
.Llen_loop:
    cmpb    $0, (%rdi,%rax)
    je      .Llen_done
    incq    %rax
    jmp     .Llen_loop
.Llen_done:
    ret
    .size str_len, .-str_len

# %rdi, %rsi = C strings -> %rax = 1 if equal, else 0
    .type streq, @function
streq:
    movb    (%rdi), %al
    movb    (%rsi), %r8b
.Lstreq_loop:
    cmpb    %r8b, %al
    jne     .Lstreq_no
    testb   %al, %al
    jz      .Lstreq_yes
    incq    %rdi
    incq    %rsi
    movb    (%rdi), %al
    movb    (%rsi), %r8b
    jmp     .Lstreq_loop
.Lstreq_yes:
    movl    $1, %eax
    ret
.Lstreq_no:
    xorl    %eax, %eax
    ret
    .size streq, .-streq

# ============================================================================
# vector
# ============================================================================

# tbox_vector *tbox_vector_init(size_t initial_cap)
    .globl tbox_vector_init
    .type tbox_vector_init, @function
tbox_vector_init:
    pushq   %rbp
    movq    %rsp, %rbp
    pushq   %rbx
    subq    $40, %rsp                # 8 + 40 = 48 -> 16-byte aligned
    movq    %rdi, %rbx
    testq   %rbx, %rbx
    jnz     .Lvi_cap_ok
    movl    $8, %ebx
.Lvi_cap_ok:
    movl    $24, %edi
    call    malloc@PLT
    testq   %rax, %rax
    jz      .Lvi_fail
    movq    %rax, 32(%rsp)
    movq    %rbx, %rdi
    shlq    $3, %rdi
    call    malloc@PLT
    testq   %rax, %rax
    jz      .Lvi_free_struct
    movq    32(%rsp), %rdx
    movq    %rax, 0(%rdx)
    movq    $0, 8(%rdx)
    movq    %rbx, 16(%rdx)
    movq    %rdx, %rax
    jmp     .Lvi_done
.Lvi_free_struct:
    movq    32(%rsp), %rdi
    call    free@PLT
.Lvi_fail:
    xorl    %eax, %eax
.Lvi_done:
    addq    $40, %rsp
    popq    %rbx
    popq    %rbp
    ret
    .size tbox_vector_init, .-tbox_vector_init

# void tbox_vector_exit(tbox_vector *v)
    .globl tbox_vector_exit
    .type tbox_vector_exit, @function
tbox_vector_exit:
    testq   %rdi, %rdi
    jz      .Lvx_ret
    pushq   %rbp
    movq    %rsp, %rbp
    pushq   %rbx
    subq    $40, %rsp
    movq    %rdi, %rbx
    movq    (%rbx), %rdi
    call    free@PLT
    movq    %rbx, %rdi
    call    free@PLT
    addq    $40, %rsp
    popq    %rbx
    popq    %rbp
.Lvx_ret:
    ret
    .size tbox_vector_exit, .-tbox_vector_exit

# int tbox_vector_append(tbox_vector *v, void *item)
    .globl tbox_vector_append
    .type tbox_vector_append, @function
tbox_vector_append:
    pushq   %rbp
    movq    %rsp, %rbp
    pushq   %rbx
    pushq   %r12
    pushq   %r13
    subq    $8, %rsp                 # 24 + 8 = 32 -> aligned
    movq    %rdi, %rbx
    movq    %rsi, %r12
    movq    8(%rbx), %rax
    cmpq    16(%rbx), %rax
    jb      .Lva_space
    movq    16(%rbx), %r13
    testq   %r13, %r13
    jnz     .Lva_double
    movl    $8, %r13d
    jmp     .Lva_grow
.Lva_double:
    shlq    $1, %r13
.Lva_grow:
    movq    (%rbx), %rdi
    movq    %r13, %rsi
    shlq    $3, %rsi
    call    realloc@PLT
    testq   %rax, %rax
    jz      .Lva_fail
    movq    %rax, 0(%rbx)
    movq    %r13, 16(%rbx)
.Lva_space:
    movq    (%rbx), %rdx
    movq    8(%rbx), %rax
    movq    %r12, (%rdx,%rax,8)
    incq    %rax
    movq    %rax, 8(%rbx)
    xorl    %eax, %eax
    jmp     .Lva_done
.Lva_fail:
    movl    $-1, %eax
.Lva_done:
    addq    $8, %rsp
    popq    %r13
    popq    %r12
    popq    %rbx
    popq    %rbp
    ret
    .size tbox_vector_append, .-tbox_vector_append

# void *tbox_vector_get(const tbox_vector *v, size_t index)
    .globl tbox_vector_get
    .type tbox_vector_get, @function
tbox_vector_get:
    xorl    %eax, %eax
    cmpq    8(%rdi), %rsi
    jae     .Lvg_ret
    movq    (%rdi), %rax
    movq    (%rax,%rsi,8), %rax
.Lvg_ret:
    ret
    .size tbox_vector_get, .-tbox_vector_get

# int tbox_vector_set(tbox_vector *v, size_t index, void *item)
    .globl tbox_vector_set
    .type tbox_vector_set, @function
tbox_vector_set:
    xorl    %eax, %eax
    cmpq    8(%rdi), %rsi
    jae     .Lvs_bad
    movq    (%rdi), %rcx
    movq    %rdx, (%rcx,%rsi,8)
    ret
.Lvs_bad:
    movl    $-1, %eax
    ret
    .size tbox_vector_set, .-tbox_vector_set

# void *tbox_vector_pop(tbox_vector *v)
    .globl tbox_vector_pop
    .type tbox_vector_pop, @function
tbox_vector_pop:
    movq    8(%rdi), %rax
    testq   %rax, %rax
    jz      .Lvp_empty
    decq    %rax
    movq    %rax, 8(%rdi)
    movq    (%rdi), %rdx
    movq    (%rdx,%rax,8), %rax
    ret
.Lvp_empty:
    xorl    %eax, %eax
    ret
    .size tbox_vector_pop, .-tbox_vector_pop

# size_t tbox_vector_size(const tbox_vector *v)
    .globl tbox_vector_size
    .type tbox_vector_size, @function
tbox_vector_size:
    movq    8(%rdi), %rax
    ret
    .size tbox_vector_size, .-tbox_vector_size

# size_t tbox_vector_capacity(const tbox_vector *v)
    .globl tbox_vector_capacity
    .type tbox_vector_capacity, @function
tbox_vector_capacity:
    movq    16(%rdi), %rax
    ret
    .size tbox_vector_capacity, .-tbox_vector_capacity

# ============================================================================
# list
#   list: +0 head, +8 tail, +16 size
#   node: +0 next, +8 prev, +16 data
# ============================================================================

# tbox_list *tbox_list_init(void)
    .globl tbox_list_init
    .type tbox_list_init, @function
tbox_list_init:
    pushq   %rbp
    movq    %rsp, %rbp
    subq    $32, %rsp
    movl    $24, %edi
    call    malloc@PLT
    testq   %rax, %rax
    jz      .Lli_fail
    movq    $0, 0(%rax)
    movq    $0, 8(%rax)
    movq    $0, 16(%rax)
    jmp     .Lli_done
.Lli_fail:
    xorl    %eax, %eax
.Lli_done:
    addq    $32, %rsp
    popq    %rbp
    ret
    .size tbox_list_init, .-tbox_list_init

# void tbox_list_exit(tbox_list *l)
    .globl tbox_list_exit
    .type tbox_list_exit, @function
tbox_list_exit:
    testq   %rdi, %rdi
    jz      .Llx_ret
    pushq   %rbp
    movq    %rsp, %rbp
    pushq   %rbx
    pushq   %r12
    subq    $16, %rsp
    movq    %rdi, %r12
    movq    (%rdi), %rbx
.Llx_loop:
    testq   %rbx, %rbx
    jz      .Llx_free_list
    movq    (%rbx), %rax
    movq    %rax, 0(%rsp)
    movq    %rbx, %rdi
    call    free@PLT
    movq    0(%rsp), %rbx
    jmp     .Llx_loop
.Llx_free_list:
    movq    %r12, %rdi
    call    free@PLT
    addq    $16, %rsp
    popq    %r12
    popq    %rbx
    popq    %rbp
.Llx_ret:
    ret
    .size tbox_list_exit, .-tbox_list_exit

# int tbox_list_append(tbox_list *l, void *item)
    .globl tbox_list_append
    .type tbox_list_append, @function
tbox_list_append:
    pushq   %rbp
    movq    %rsp, %rbp
    pushq   %rbx
    pushq   %r12
    movq    %rdi, %rbx
    movq    %rsi, %r12
    movl    $24, %edi
    call    malloc@PLT
    testq   %rax, %rax
    jz      .Lla_fail
    movq    $0, 0(%rax)
    movq    8(%rbx), %rdx
    movq    %rdx, 8(%rax)
    movq    %r12, 16(%rax)
    testq   %rdx, %rdx
    jz      .Lla_first
    movq    %rax, 0(%rdx)
    jmp     .Lla_set_tail
.Lla_first:
    movq    %rax, 0(%rbx)
.Lla_set_tail:
    movq    %rax, 8(%rbx)
    incq    16(%rbx)
    xorl    %eax, %eax
    jmp     .Lla_done
.Lla_fail:
    movl    $-1, %eax
.Lla_done:
    popq    %r12
    popq    %rbx
    popq    %rbp
    ret
    .size tbox_list_append, .-tbox_list_append

# int tbox_list_prepend(tbox_list *l, void *item)
    .globl tbox_list_prepend
    .type tbox_list_prepend, @function
tbox_list_prepend:
    pushq   %rbp
    movq    %rsp, %rbp
    pushq   %rbx
    pushq   %r12
    movq    %rdi, %rbx
    movq    %rsi, %r12
    movl    $24, %edi
    call    malloc@PLT
    testq   %rax, %rax
    jz      .Llp_fail
    movq    0(%rbx), %rdx
    movq    %rdx, 0(%rax)
    movq    $0, 8(%rax)
    movq    %r12, 16(%rax)
    testq   %rdx, %rdx
    jz      .Llp_first
    movq    %rax, 8(%rdx)
    jmp     .Llp_set_head
.Llp_first:
    movq    %rax, 8(%rbx)
.Llp_set_head:
    movq    %rax, 0(%rbx)
    incq    16(%rbx)
    xorl    %eax, %eax
    jmp     .Llp_done
.Llp_fail:
    movl    $-1, %eax
.Llp_done:
    popq    %r12
    popq    %rbx
    popq    %rbp
    ret
    .size tbox_list_prepend, .-tbox_list_prepend

# void *tbox_list_pop_front(tbox_list *l)
    .globl tbox_list_pop_front
    .type tbox_list_pop_front, @function
tbox_list_pop_front:
    movq    0(%rdi), %rax
    testq   %rax, %rax
    jz      .Lpf_empty
    pushq   %rbp
    movq    %rsp, %rbp
    pushq   %rbx
    pushq   %r12
    subq    $32, %rsp
    movq    %rax, %rbx
    movq    0(%rax), %rdx
    movq    %rdx, 0(%rdi)
    testq   %rdx, %rdx
    jz      .Lpf_was_only
    movq    $0, 8(%rdx)
    jmp     .Lpf_fin
.Lpf_was_only:
    movq    $0, 8(%rdi)
.Lpf_fin:
    decq    16(%rdi)
    movq    16(%rbx), %r12
    movq    %rbx, %rdi
    call    free@PLT
    movq    %r12, %rax
    addq    $32, %rsp
    popq    %r12
    popq    %rbx
    popq    %rbp
    ret
.Lpf_empty:
    xorl    %eax, %eax
    ret
    .size tbox_list_pop_front, .-tbox_list_pop_front

# void *tbox_list_pop_back(tbox_list *l)
    .globl tbox_list_pop_back
    .type tbox_list_pop_back, @function
tbox_list_pop_back:
    movq    8(%rdi), %rax
    testq   %rax, %rax
    jz      .Lpb_empty
    pushq   %rbp
    movq    %rsp, %rbp
    pushq   %rbx
    pushq   %r12
    subq    $32, %rsp
    movq    %rax, %rbx
    movq    8(%rax), %rdx
    movq    %rdx, 8(%rdi)
    testq   %rdx, %rdx
    jz      .Lpb_was_only
    movq    $0, 0(%rdx)
    jmp     .Lpb_fin
.Lpb_was_only:
    movq    $0, 0(%rdi)
.Lpb_fin:
    decq    16(%rdi)
    movq    16(%rbx), %r12
    movq    %rbx, %rdi
    call    free@PLT
    movq    %r12, %rax
    addq    $32, %rsp
    popq    %r12
    popq    %rbx
    popq    %rbp
    ret
.Lpb_empty:
    xorl    %eax, %eax
    ret
    .size tbox_list_pop_back, .-tbox_list_pop_back

# size_t tbox_list_size(const tbox_list *l)
    .globl tbox_list_size
    .type tbox_list_size, @function
tbox_list_size:
    movq    16(%rdi), %rax
    ret
    .size tbox_list_size, .-tbox_list_size

# ============================================================================
# hashmap
#   map:  +0 buckets, +8 cap, +16 size
#   node: +0 next, +8 hash, +16 key, +24 value
# ============================================================================

# internal: int hm_grow(tbox_hashmap *m)   %rdi = m
    .type hm_grow, @function
hm_grow:
    pushq   %rbp
    movq    %rsp, %rbp
    pushq   %rbx
    pushq   %r12
    pushq   %r13
    pushq   %r14
    pushq   %r15
    subq    $8, %rsp                 # 40 + 8 = 48 -> aligned
    movq    %rdi, %rbx
    movq    8(%rbx), %r12            # old cap
    movq    %r12, %r13
    shlq    $1, %r13                 # new cap
    movq    %r13, %rdi
    movl    $8, %esi
    call    calloc@PLT
    testq   %rax, %rax
    jz      .Lhg_fail
    movq    %rax, %r14               # new buckets
    movq    0(%rbx), %r15            # old buckets
    xorl    %ecx, %ecx
.Lhg_scan:
    cmpq    %r12, %rcx
    jae     .Lhg_scanned
    movq    (%r15,%rcx,8), %rax
.Lhg_chain:
    testq   %rax, %rax
    jz      .Lhg_next_bucket
    movq    0(%rax), %r10
    movq    8(%rax), %rdx
    movq    %r13, %r8
    decq    %r8
    andq    %r8, %rdx
    movq    (%r14,%rdx,8), %r9
    movq    %r9, 0(%rax)
    movq    %rax, (%r14,%rdx,8)
    movq    %r10, %rax
    jmp     .Lhg_chain
.Lhg_next_bucket:
    incq    %rcx
    jmp     .Lhg_scan
.Lhg_scanned:
    movq    %r15, %rdi
    call    free@PLT
    movq    %r14, 0(%rbx)
    movq    %r13, 8(%rbx)
    xorl    %eax, %eax
    jmp     .Lhg_done
.Lhg_fail:
    movl    $-1, %eax
.Lhg_done:
    addq    $8, %rsp
    popq    %r15
    popq    %r14
    popq    %r13
    popq    %r12
    popq    %rbx
    popq    %rbp
    ret
    .size hm_grow, .-hm_grow

# tbox_hashmap *tbox_hashmap_init(size_t initial_cap)
    .globl tbox_hashmap_init
    .type tbox_hashmap_init, @function
tbox_hashmap_init:
    pushq   %rbp
    movq    %rsp, %rbp
    pushq   %rbx
    subq    $40, %rsp
    movq    %rdi, %rbx
    cmpq    $16, %rbx
    jae     .Lhi_round
    movl    $16, %ebx
.Lhi_round:
    movl    $16, %eax
.Lhi_round_loop:
    cmpq    %rbx, %rax
    jae     .Lhi_rounded
    shlq    $1, %rax
    jmp     .Lhi_round_loop
.Lhi_rounded:
    movq    %rax, %rbx
    movl    $24, %edi
    call    malloc@PLT
    testq   %rax, %rax
    jz      .Lhi_fail
    movq    %rax, 32(%rsp)
    movq    %rbx, %rdi
    movl    $8, %esi
    call    calloc@PLT
    testq   %rax, %rax
    jz      .Lhi_free_struct
    movq    32(%rsp), %rdx
    movq    %rax, 0(%rdx)
    movq    %rbx, 8(%rdx)
    movq    $0, 16(%rdx)
    movq    %rdx, %rax
    jmp     .Lhi_done
.Lhi_free_struct:
    movq    32(%rsp), %rdi
    call    free@PLT
.Lhi_fail:
    xorl    %eax, %eax
.Lhi_done:
    addq    $40, %rsp
    popq    %rbx
    popq    %rbp
    ret
    .size tbox_hashmap_init, .-tbox_hashmap_init

# void tbox_hashmap_exit(tbox_hashmap *m)
    .globl tbox_hashmap_exit
    .type tbox_hashmap_exit, @function
tbox_hashmap_exit:
    testq   %rdi, %rdi
    jz      .Lhx_ret
    pushq   %rbp
    movq    %rsp, %rbp
    pushq   %rbx
    pushq   %r12
    pushq   %r13
    pushq   %r14
    pushq   %r15
    subq    $8, %rsp                 # 40 + 8 = 48 -> aligned
    movq    %rdi, %rbx
    movq    0(%rbx), %r12            # buckets
    movq    8(%rbx), %r13            # cap
    xorl    %r14d, %r14d
.Lhx_bucket:
    cmpq    %r13, %r14
    jae     .Lhx_free_all
    movq    (%r12,%r14,8), %r15
.Lhx_node:
    testq   %r15, %r15
    jz      .Lhx_next_bucket
    movq    0(%r15), %rax
    movq    %rax, 0(%rsp)
    movq    16(%r15), %rdi
    call    free@PLT
    movq    %r15, %rdi
    call    free@PLT
    movq    0(%rsp), %r15
    jmp     .Lhx_node
.Lhx_next_bucket:
    incq    %r14
    jmp     .Lhx_bucket
.Lhx_free_all:
    movq    %r12, %rdi
    call    free@PLT
    movq    %rbx, %rdi
    call    free@PLT
    addq    $8, %rsp
    popq    %r15
    popq    %r14
    popq    %r13
    popq    %r12
    popq    %rbx
    popq    %rbp
.Lhx_ret:
    ret
    .size tbox_hashmap_exit, .-tbox_hashmap_exit

# int tbox_hashmap_set(tbox_hashmap *m, const char *key, void *value)
    .globl tbox_hashmap_set
    .type tbox_hashmap_set, @function
tbox_hashmap_set:
    pushq   %rbp
    movq    %rsp, %rbp
    pushq   %rbx
    pushq   %r12
    pushq   %r13
    subq    $56, %rsp                # 24 + 56 = 80 -> aligned
    movq    %rdi, %rbx               # m
    movq    %rsi, %r12               # key
    movq    %rdx, %r13               # value

    # grow when size >= cap - cap/4
    movq    8(%rbx), %rax
    movq    %rax, %rdx
    shrq    $2, %rdx
    subq    %rdx, %rax
    cmpq    %rax, 16(%rbx)
    jb      .Lhs_no_grow
    movq    %rbx, %rdi
    call    hm_grow
    testl   %eax, %eax
    js      .Lhs_fail
.Lhs_no_grow:
    movq    %r12, %rdi
    call    hash_string
    movq    %rax, 32(%rsp)           # hash
    movq    8(%rbx), %rcx
    decq    %rcx
    andq    %rax, %rcx
    movq    %rcx, 0(%rsp)            # bucket index
    movq    0(%rbx), %rdx
    movq    (%rdx,%rcx,8), %rax
.Lhs_check:
    testq   %rax, %rax
    jz      .Lhs_insert
    movq    %rax, 8(%rsp)            # node
    movq    16(%rax), %rdi
    movq    %r12, %rsi
    call    streq
    movq    8(%rsp), %rdx
    testl   %eax, %eax
    jnz     .Lhs_update
    movq    0(%rdx), %rax
    jmp     .Lhs_check
.Lhs_update:
    movq    %r13, 24(%rdx)
    xorl    %eax, %eax
    jmp     .Lhs_done

.Lhs_insert:
    movl    $32, %edi
    call    malloc@PLT
    testq   %rax, %rax
    jz      .Lhs_fail
    movq    %rax, 8(%rsp)            # new node
    movq    %r12, %rdi
    call    str_len
    movq    %rax, 16(%rsp)           # key length
    leaq    1(%rax), %rdi
    call    malloc@PLT
    testq   %rax, %rax
    jz      .Lhs_free_node
    movq    %rax, 24(%rsp)           # key copy
    movq    16(%rsp), %rcx
    leaq    1(%rcx), %rcx
    movq    %rax, %rdi
    movq    %r12, %rsi
.Lhs_copy_key:
    testq   %rcx, %rcx
    jz      .Lhs_copied
    movb    (%rsi), %al
    movb    %al, (%rdi)
    incq    %rsi
    incq    %rdi
    decq    %rcx
    jmp     .Lhs_copy_key
.Lhs_copied:
    movq    8(%rsp), %rax            # node
    movq    24(%rsp), %rdx           # key copy
    movq    %rdx, 16(%rax)
    movq    32(%rsp), %r8            # hash
    movq    %r8, 8(%rax)
    movq    %r13, 24(%rax)
    movq    0(%rsp), %rcx            # bucket index
    movq    0(%rbx), %rdx
    movq    (%rdx,%rcx,8), %r8
    movq    %r8, 0(%rax)
    movq    %rax, (%rdx,%rcx,8)
    incq    16(%rbx)
    xorl    %eax, %eax
    jmp     .Lhs_done
.Lhs_free_node:
    movq    8(%rsp), %rdi
    call    free@PLT
.Lhs_fail:
    movl    $-1, %eax
.Lhs_done:
    addq    $56, %rsp
    popq    %r13
    popq    %r12
    popq    %rbx
    popq    %rbp
    ret
    .size tbox_hashmap_set, .-tbox_hashmap_set

# void *tbox_hashmap_get(const tbox_hashmap *m, const char *key)
    .globl tbox_hashmap_get
    .type tbox_hashmap_get, @function
tbox_hashmap_get:
    pushq   %rbp
    movq    %rsp, %rbp
    pushq   %rbx
    pushq   %r12
    pushq   %r13
    subq    $24, %rsp                # 24 + 24 = 48 -> aligned
    movq    %rdi, %rbx
    movq    %rsi, %r12
    movq    %r12, %rdi
    call    hash_string
    movq    8(%rbx), %rdx
    decq    %rdx
    andq    %rdx, %rax
    movq    0(%rbx), %rdx
    movq    (%rdx,%rax,8), %r13
.Lhget_loop:
    testq   %r13, %r13
    jz      .Lhget_miss
    movq    16(%r13), %rdi
    movq    %r12, %rsi
    call    streq
    testl   %eax, %eax
    jnz     .Lhget_hit
    movq    0(%r13), %r13
    jmp     .Lhget_loop
.Lhget_hit:
    movq    24(%r13), %rax
    jmp     .Lhget_done
.Lhget_miss:
    xorl    %eax, %eax
.Lhget_done:
    addq    $24, %rsp
    popq    %r13
    popq    %r12
    popq    %rbx
    popq    %rbp
    ret
    .size tbox_hashmap_get, .-tbox_hashmap_get

# int tbox_hashmap_del(tbox_hashmap *m, const char *key)
    .globl tbox_hashmap_del
    .type tbox_hashmap_del, @function
tbox_hashmap_del:
    pushq   %rbp
    movq    %rsp, %rbp
    pushq   %rbx
    pushq   %r12
    pushq   %r13
    pushq   %r14
    subq    $32, %rsp                # 32 + 32 = 64 -> aligned
    movq    %rdi, %rbx               # m
    movq    %rsi, %r12               # key
    movq    %r12, %rdi
    call    hash_string
    movq    8(%rbx), %r13
    decq    %r13
    andq    %rax, %r13               # bucket index
    movq    0(%rbx), %rdx
    movq    (%rdx,%r13,8), %rax
    movq    %rax, 0(%rsp)            # node
    xorl    %r14d, %r14d             # prev
.Lhd_loop:
    movq    0(%rsp), %rax
    testq   %rax, %rax
    jz      .Lhd_miss
    movq    16(%rax), %rdi
    movq    %r12, %rsi
    call    streq
    testl   %eax, %eax
    jnz     .Lhd_found
    movq    0(%rsp), %rax
    movq    %rax, %r14
    movq    0(%rax), %rax
    movq    %rax, 0(%rsp)
    jmp     .Lhd_loop
.Lhd_found:
    movq    0(%rsp), %rdi            # node
    movq    0(%rdi), %rax            # next
    testq   %r14, %r14
    jz      .Lhd_head
    movq    %rax, 0(%r14)
    jmp     .Lhd_unlinked
.Lhd_head:
    movq    0(%rbx), %rdx
    movq    %rax, (%rdx,%r13,8)
.Lhd_unlinked:
    movq    16(%rdi), %rdi           # key
    call    free@PLT
    movq    0(%rsp), %rdi
    call    free@PLT
    decq    16(%rbx)
    xorl    %eax, %eax
    jmp     .Lhd_done
.Lhd_miss:
    movl    $-1, %eax
.Lhd_done:
    addq    $32, %rsp
    popq    %r14
    popq    %r13
    popq    %r12
    popq    %rbx
    popq    %rbp
    ret
    .size tbox_hashmap_del, .-tbox_hashmap_del

# size_t tbox_hashmap_size(const tbox_hashmap *m)
    .globl tbox_hashmap_size
    .type tbox_hashmap_size, @function
tbox_hashmap_size:
    movq    16(%rdi), %rax
    ret
    .size tbox_hashmap_size, .-tbox_hashmap_size

# ============================================================================
# stack
#   +0 data, +8 size, +16 cap
# ============================================================================

# tbox_stack *tbox_stack_init(size_t initial_cap)
    .globl tbox_stack_init
    .type tbox_stack_init, @function
tbox_stack_init:
    pushq   %rbp
    movq    %rsp, %rbp
    pushq   %rbx
    subq    $40, %rsp
    movq    %rdi, %rbx
    testq   %rbx, %rbx
    jnz     .Lsi_cap_ok
    movl    $8, %ebx
.Lsi_cap_ok:
    movl    $24, %edi
    call    malloc@PLT
    testq   %rax, %rax
    jz      .Lsi_fail
    movq    %rax, 32(%rsp)
    movq    %rbx, %rdi
    shlq    $3, %rdi
    call    malloc@PLT
    testq   %rax, %rax
    jz      .Lsi_free_struct
    movq    32(%rsp), %rdx
    movq    %rax, 0(%rdx)
    movq    $0, 8(%rdx)
    movq    %rbx, 16(%rdx)
    movq    %rdx, %rax
    jmp     .Lsi_done
.Lsi_free_struct:
    movq    32(%rsp), %rdi
    call    free@PLT
.Lsi_fail:
    xorl    %eax, %eax
.Lsi_done:
    addq    $40, %rsp
    popq    %rbx
    popq    %rbp
    ret
    .size tbox_stack_init, .-tbox_stack_init

# void tbox_stack_exit(tbox_stack *s)
    .globl tbox_stack_exit
    .type tbox_stack_exit, @function
tbox_stack_exit:
    testq   %rdi, %rdi
    jz      .Lsx_ret
    pushq   %rbp
    movq    %rsp, %rbp
    pushq   %rbx
    subq    $40, %rsp
    movq    %rdi, %rbx
    movq    (%rbx), %rdi
    call    free@PLT
    movq    %rbx, %rdi
    call    free@PLT
    addq    $40, %rsp
    popq    %rbx
    popq    %rbp
.Lsx_ret:
    ret
    .size tbox_stack_exit, .-tbox_stack_exit

# int tbox_stack_push(tbox_stack *s, void *item)
    .globl tbox_stack_push
    .type tbox_stack_push, @function
tbox_stack_push:
    pushq   %rbp
    movq    %rsp, %rbp
    pushq   %rbx
    pushq   %r12
    pushq   %r13
    subq    $8, %rsp
    movq    %rdi, %rbx
    movq    %rsi, %r12
    movq    8(%rbx), %rax
    cmpq    16(%rbx), %rax
    jb      .Lsp_space
    movq    16(%rbx), %r13
    testq   %r13, %r13
    jnz     .Lsp_double
    movl    $8, %r13d
    jmp     .Lsp_grow
.Lsp_double:
    shlq    $1, %r13
.Lsp_grow:
    movq    (%rbx), %rdi
    movq    %r13, %rsi
    shlq    $3, %rsi
    call    realloc@PLT
    testq   %rax, %rax
    jz      .Lsp_fail
    movq    %rax, 0(%rbx)
    movq    %r13, 16(%rbx)
.Lsp_space:
    movq    (%rbx), %rdx
    movq    8(%rbx), %rax
    movq    %r12, (%rdx,%rax,8)
    incq    %rax
    movq    %rax, 8(%rbx)
    xorl    %eax, %eax
    jmp     .Lsp_done
.Lsp_fail:
    movl    $-1, %eax
.Lsp_done:
    addq    $8, %rsp
    popq    %r13
    popq    %r12
    popq    %rbx
    popq    %rbp
    ret
    .size tbox_stack_push, .-tbox_stack_push

# void *tbox_stack_pop(tbox_stack *s)
    .globl tbox_stack_pop
    .type tbox_stack_pop, @function
tbox_stack_pop:
    movq    8(%rdi), %rax
    testq   %rax, %rax
    jz      .Lspot_empty
    decq    %rax
    movq    %rax, 8(%rdi)
    movq    (%rdi), %rdx
    movq    (%rdx,%rax,8), %rax
    ret
.Lspot_empty:
    xorl    %eax, %eax
    ret
    .size tbox_stack_pop, .-tbox_stack_pop

# void *tbox_stack_top(const tbox_stack *s)
    .globl tbox_stack_top
    .type tbox_stack_top, @function
tbox_stack_top:
    movq    8(%rdi), %rax
    testq   %rax, %rax
    jz      .Lstp_empty
    decq    %rax
    movq    (%rdi), %rdx
    movq    (%rdx,%rax,8), %rax
    ret
.Lstp_empty:
    xorl    %eax, %eax
    ret
    .size tbox_stack_top, .-tbox_stack_top

# size_t tbox_stack_size(const tbox_stack *s)
    .globl tbox_stack_size
    .type tbox_stack_size, @function
tbox_stack_size:
    movq    8(%rdi), %rax
    ret
    .size tbox_stack_size, .-tbox_stack_size

# ============================================================================
# queue
#   +0 data, +8 head, +16 tail, +24 size, +32 cap
# ============================================================================

# internal: round %rbx up to a power of two >= 8, result in %rbx / %rax
    .type queue_cap, @function
queue_cap:
    cmpq    $8, %rbx
    jae     .Lqc_round
    movl    $8, %ebx
.Lqc_round:
    movl    $8, %eax
.Lqc_loop:
    cmpq    %rbx, %rax
    jae     .Lqc_done
    shlq    $1, %rax
    jmp     .Lqc_loop
.Lqc_done:
    movq    %rax, %rbx
    ret
    .size queue_cap, .-queue_cap

# tbox_queue *tbox_queue_init(size_t initial_cap)
    .globl tbox_queue_init
    .type tbox_queue_init, @function
tbox_queue_init:
    pushq   %rbp
    movq    %rsp, %rbp
    pushq   %rbx
    subq    $40, %rsp
    movq    %rdi, %rbx
    call    queue_cap
    movl    $40, %edi
    call    malloc@PLT
    testq   %rax, %rax
    jz      .Lqi_fail
    movq    %rax, 32(%rsp)
    movq    %rbx, %rdi
    shlq    $3, %rdi
    call    malloc@PLT
    testq   %rax, %rax
    jz      .Lqi_free_struct
    movq    32(%rsp), %rdx
    movq    %rax, 0(%rdx)
    movq    $0, 8(%rdx)
    movq    $0, 16(%rdx)
    movq    $0, 24(%rdx)
    movq    %rbx, 32(%rdx)
    movq    %rdx, %rax
    jmp     .Lqi_done
.Lqi_free_struct:
    movq    32(%rsp), %rdi
    call    free@PLT
.Lqi_fail:
    xorl    %eax, %eax
.Lqi_done:
    addq    $40, %rsp
    popq    %rbx
    popq    %rbp
    ret
    .size tbox_queue_init, .-tbox_queue_init

# void tbox_queue_exit(tbox_queue *q)
    .globl tbox_queue_exit
    .type tbox_queue_exit, @function
tbox_queue_exit:
    testq   %rdi, %rdi
    jz      .Lqx_ret
    pushq   %rbp
    movq    %rsp, %rbp
    pushq   %rbx
    subq    $40, %rsp
    movq    %rdi, %rbx
    movq    (%rbx), %rdi
    call    free@PLT
    movq    %rbx, %rdi
    call    free@PLT
    addq    $40, %rsp
    popq    %rbx
    popq    %rbp
.Lqx_ret:
    ret
    .size tbox_queue_exit, .-tbox_queue_exit

# int tbox_queue_push(tbox_queue *q, void *item)
    .globl tbox_queue_push
    .type tbox_queue_push, @function
tbox_queue_push:
    pushq   %rbp
    movq    %rsp, %rbp
    pushq   %rbx
    pushq   %r12
    pushq   %r13
    pushq   %r14
    movq    %rdi, %rbx
    movq    %rsi, %r12
    movq    24(%rbx), %rax
    cmpq    32(%rbx), %rax
    jb      .Lqp_space

    movq    32(%rbx), %r14           # new cap = old cap * 2
    shlq    $1, %r14
    movq    %r14, %rdi
    shlq    $3, %rdi
    call    malloc@PLT
    testq   %rax, %rax
    jz      .Lqp_fail
    movq    %rax, %r13               # new data
    movq    24(%rbx), %rcx           # size
    xorl    %edx, %edx               # i
    movq    8(%rbx), %r8             # head
    movq    0(%rbx), %r9             # old data
    movq    32(%rbx), %r10           # old cap
    decq    %r10                     # mask
.Lqp_copy:
    cmpq    %rcx, %rdx
    jae     .Lqp_copied
    movq    %r8, %r11
    addq    %rdx, %r11
    andq    %r10, %r11
    movq    (%r9,%r11,8), %r11
    movq    %r11, (%r13,%rdx,8)
    incq    %rdx
    jmp     .Lqp_copy
.Lqp_copied:
    movq    %r9, %rdi
    call    free@PLT
    movq    %r13, 0(%rbx)
    movq    $0, 8(%rbx)
    movq    24(%rbx), %rax
    movq    %rax, 16(%rbx)           # tail = size
    movq    %r14, 32(%rbx)
.Lqp_space:
    movq    16(%rbx), %rax           # tail
    movq    0(%rbx), %rdx
    movq    %r12, (%rdx,%rax,8)
    incq    %rax
    movq    32(%rbx), %rdx
    decq    %rdx
    andq    %rdx, %rax
    movq    %rax, 16(%rbx)
    incq    24(%rbx)
    xorl    %eax, %eax
    jmp     .Lqp_done
.Lqp_fail:
    movl    $-1, %eax
.Lqp_done:
    popq    %r14
    popq    %r13
    popq    %r12
    popq    %rbx
    popq    %rbp
    ret
    .size tbox_queue_push, .-tbox_queue_push

# void *tbox_queue_pop(tbox_queue *q)
    .globl tbox_queue_pop
    .type tbox_queue_pop, @function
tbox_queue_pop:
    movq    24(%rdi), %rax
    testq   %rax, %rax
    jz      .Lqpop_empty
    movq    0(%rdi), %rdx
    movq    8(%rdi), %rcx
    movq    (%rdx,%rcx,8), %r8
    incq    %rcx
    movq    32(%rdi), %rdx
    decq    %rdx
    andq    %rdx, %rcx
    movq    %rcx, 8(%rdi)
    decq    24(%rdi)
    movq    %r8, %rax
    ret
.Lqpop_empty:
    xorl    %eax, %eax
    ret
    .size tbox_queue_pop, .-tbox_queue_pop

# void *tbox_queue_front(const tbox_queue *q)
    .globl tbox_queue_front
    .type tbox_queue_front, @function
tbox_queue_front:
    movq    24(%rdi), %rax
    testq   %rax, %rax
    jz      .Lqf_empty
    movq    0(%rdi), %rdx
    movq    8(%rdi), %rax
    movq    (%rdx,%rax,8), %rax
    ret
.Lqf_empty:
    xorl    %eax, %eax
    ret
    .size tbox_queue_front, .-tbox_queue_front

# size_t tbox_queue_size(const tbox_queue *q)
    .globl tbox_queue_size
    .type tbox_queue_size, @function
tbox_queue_size:
    movq    24(%rdi), %rax
    ret
    .size tbox_queue_size, .-tbox_queue_size

    .section .note.GNU-stack,"",@progbits
