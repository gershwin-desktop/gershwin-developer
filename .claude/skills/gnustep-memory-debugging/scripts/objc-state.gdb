# objc-state.gdb - read an object's class, retain count and pending
# autoreleases from a running process with one-shot runtime calls. gdb has
# no ObjC here, so every objc_msgSend needs an explicit function-pointer
# cast and selectors/classes go through sel_registerName/objc_getClass.
# A retain count that stays > 0 with 0 pending autoreleases after the pool
# drained means a real owner, not a lazy pool. Replace 0xOBJ.
#   sudo gdb -p <pid> -batch -x objc-state.gdb
set pagination off
print (char *)object_getClassName((void *)0xOBJ)
print (unsigned long)((unsigned long (*)(void*,void*,void*))objc_msgSend)((void *)0xOBJ, (void *)sel_registerName("retainCount"), (void*)0)
print (unsigned long)((unsigned long (*)(void*,void*,void*))objc_msgSend)((void *)objc_getClass("NSAutoreleasePool"), (void *)sel_registerName("autoreleaseCountForObject:"), (void *)0xOBJ)
detach
