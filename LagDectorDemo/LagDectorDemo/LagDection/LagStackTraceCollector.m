//
//  LagStackTraceCollector.m
//  LagDetection
//
//  堆栈追踪收集器 - 可追溯性支持（包含符号化处理）
//

#import "LagStackTraceCollector.h"
#import "LagDetectionConfig.h"
#import <dlfcn.h>
#import <mach-o/dyld.h>
#import <execinfo.h>
#import <mach/mach.h>
#import <mach/thread_info.h>
#import <mach/thread_act.h>
#import <pthread.h>
#import <mach/mach_init.h>
#if defined(__arm64__) || defined(__aarch64__)
#import <mach/arm/thread_status.h>
#elif defined(__x86_64__) || defined(__i386__)
#import <mach/i386/thread_status.h>
#endif

@interface LagStackTraceCollector ()

@property (nonatomic, strong) LagDetectionConfig *config;

@end

@implementation LagStackTraceCollector

- (instancetype)initWithConfig:(LagDetectionConfig *)config {
    self = [super init];
    if (self) {
        _config = config;
    }
    return self;
}

- (void)start {
    // 可以在这里初始化一些资源
}

- (void)stop {
    // 清理资源
}

- (NSArray<NSString *> *)collectStackTraces {
    if (!self.config.enableStackTrace) {
        return @[];
    }
    
    NSMutableArray<NSString *> *stackTraces = [NSMutableArray array];
    
    // 收集主线程堆栈
    NSString *mainThreadStack = [self collectThreadStack];
    if (mainThreadStack.length > 0) {
        NSString *formatted = [self formatStackTrace:mainThreadStack];
        [stackTraces addObject:[NSString stringWithFormat:@"Main Thread:\n%@", formatted]];
    }
    
    // 收集所有线程的堆栈（可选，性能开销较大）
    if (self.config.stackTraceDepth > 20) {
        NSArray<NSString *> *allThreads = [NSThread callStackSymbols];
        if (allThreads.count > 0) {
            NSString *allThreadsString = [allThreads componentsJoinedByString:@"\n"];
            [stackTraces addObject:[NSString stringWithFormat:@"All Threads:\n%@", allThreadsString]];
        }
    }
    
    return stackTraces;
}

- (NSString *)collectThreadStack {
    // 使用NSThread.callStackSymbols获取当前线程堆栈
    NSArray<NSString *> *symbols = [NSThread callStackSymbols];
    
    // 限制堆栈深度（跳过前2个调用栈，因为它们是collectStackTraces和collectThreadStack本身）
    NSInteger skipCount = 2;
    NSInteger availableCount = MAX(0, (NSInteger)symbols.count - skipCount);
    NSInteger maxDepth = MIN(self.config.stackTraceDepth, availableCount);
    
    if (maxDepth <= 0) {
        return @"";
    }
    
    NSArray<NSString *> *limitedSymbols = [symbols subarrayWithRange:NSMakeRange(skipCount, maxDepth)];
    
    return [limitedSymbols componentsJoinedByString:@"\n"];
}

- (NSArray<NSString *> *)collectMainThreadStackTraces {
    if (!self.config.enableStackTrace) {
        return @[];
    }
    
    NSMutableArray<NSString *> *stackTraces = [NSMutableArray array];
    
    // 方法：使用信号量让主线程收集自己的堆栈
    // 如果主线程被阻塞，这个 block 可能无法执行，但我们可以尝试
    __block NSMutableArray<NSString *> *mainThreadStack = [NSMutableArray array];
    dispatch_semaphore_t semaphore = dispatch_semaphore_create(0);
    
    // 尝试在主线程执行堆栈收集
    dispatch_async(dispatch_get_main_queue(), ^{
        // 在主线程中收集堆栈
        NSArray<NSString *> *symbols = [NSThread callStackSymbols];
        
        // 限制堆栈深度
        NSInteger maxDepth = MIN(self.config.stackTraceDepth, symbols.count);
        if (maxDepth > 0) {
            NSArray<NSString *> *limitedSymbols = [symbols subarrayWithRange:NSMakeRange(0, maxDepth)];
            [mainThreadStack addObjectsFromArray:limitedSymbols];
        }
        
        dispatch_semaphore_signal(semaphore);
    });
    
    // 等待主线程响应，超时时间 0.1 秒
    dispatch_time_t timeout = dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC));
    long result = dispatch_semaphore_wait(semaphore, timeout);
    
    if (result == 0 && mainThreadStack.count > 0) {
        // 成功获取主线程堆栈
        NSString *stackString = [mainThreadStack componentsJoinedByString:@"\n"];
        NSString *formatted = [self formatStackTrace:stackString];
        [stackTraces addObject:[NSString stringWithFormat:@"Main Thread:\n%@", formatted]];
    } else {
        // 主线程无法响应，可能被完全阻塞
        // 使用当前线程的堆栈作为备选（虽然不准确，但总比没有好）
        NSString *currentStack = [self collectThreadStack];
        if (currentStack.length > 0) {
            NSString *formatted = [self formatStackTrace:currentStack];
            [stackTraces addObject:[NSString stringWithFormat:@"Main Thread (fallback, may be monitoring thread):\n%@", formatted]];
        }
    }
    
    return stackTraces;
}

- (NSArray<NSString *> *)collectMainThreadStackUsingMach {
    if (!self.config.enableStackTrace) {
        return @[];
    }
    
    NSMutableArray<NSString *> *stackFrames = [NSMutableArray array];
    
    // 获取所有线程
    thread_act_array_t threads;
    mach_msg_type_number_t threadCount = 0;
    kern_return_t kr = task_threads(mach_task_self(), &threads, &threadCount);
    
    if (kr != KERN_SUCCESS || threadCount == 0) {
        return @[];
    }
    
    // 找到主线程（通过 pthread_main_np 判断）
    thread_t mainThread = MACH_PORT_NULL;
    pthread_t mainPthread = pthread_main_np();
    mach_port_t mainMachThread = pthread_mach_thread_np(mainPthread);
    
    for (mach_msg_type_number_t i = 0; i < threadCount; i++) {
        thread_identifier_info_data_t identifierInfo;
        mach_msg_type_number_t identifierInfoCount = THREAD_IDENTIFIER_INFO_COUNT;
        kr = thread_info(threads[i], THREAD_IDENTIFIER_INFO, (thread_info_t)&identifierInfo, &identifierInfoCount);
        if (kr == KERN_SUCCESS && identifierInfo.thread_handle == mainMachThread) {
            mainThread = threads[i];
            break;
        }
    }
    
    // 如果没找到，使用第一个线程作为备选
    if (mainThread == MACH_PORT_NULL && threadCount > 0) {
        mainThread = threads[0];
    }
    
    if (mainThread == MACH_PORT_NULL) {
        vm_deallocate(mach_task_self(), (vm_address_t)threads, threadCount * sizeof(thread_t));
        return @[];
    }
    
    // 增加堆栈深度限制，支持更深的堆栈追踪
    const int maxStackDepth = 128;  // 从64增加到128
    void *callstack[maxStackDepth];
    int frameCount = 0;
    
    // 获取主线程的寄存器状态
#if defined(__arm64__) || defined(__aarch64__)
    _STRUCT_ARM_THREAD_STATE64 state;
    mach_msg_type_number_t stateCount = ARM_THREAD_STATE64_COUNT;
    kr = thread_get_state(mainThread, ARM_THREAD_STATE64, (thread_state_t)&state, &stateCount);
    
    if (kr == KERN_SUCCESS) {
        // 获取程序计数器（PC）和栈指针（SP）、帧指针（FP）
        uintptr_t pc = (uintptr_t)state.__pc;
        uintptr_t sp = (uintptr_t)state.__sp;
        uintptr_t fp = (uintptr_t)state.__fp;
        
        // 添加当前 PC
        if (pc != 0) {
            callstack[frameCount++] = (void *)pc;
        }
        
        // 获取线程的堆栈边界信息，用于更准确的边界检查
        thread_basic_info_data_t basicInfo;
        mach_msg_type_number_t basicInfoCount = THREAD_BASIC_INFO_COUNT;
        kr = thread_info(mainThread, THREAD_BASIC_INFO, (thread_info_t)&basicInfo, &basicInfoCount);
        
        // 改进堆栈边界检测：使用更大的堆栈范围，并动态调整
        uintptr_t stackBottom = 0;
        uintptr_t stackTop = 0;
        
        if (kr == KERN_SUCCESS) {
            // 使用线程的堆栈基址和大小来估算边界
            vm_address_t stackBase = 0;
            vm_size_t stackSize = 0;
            // 尝试获取线程的堆栈信息
            // 注意：iOS 上可能无法直接获取，使用保守的估算值
            stackBottom = sp > 0x8000000 ? sp - 0x800000 : 0;  // 8MB 堆栈空间
            stackTop = sp + 0x10000;  // 向上16KB
        } else {
            // 备选方案：使用保守的固定值
            stackBottom = sp > 0x1000000 ? sp - 0x1000000 : 0;  // 16MB 堆栈空间
            stackTop = sp + 0x10000;
        }
        
        // 从帧指针开始遍历堆栈帧
        uintptr_t currentFP = fp;
        uintptr_t lastFP = 0;
        int consecutiveFailures = 0;
        const int maxConsecutiveFailures = 3;  // 允许连续3次失败
        
        // 增加遍历深度限制
        int maxIterations = MIN(maxStackDepth - 1, (int)self.config.stackTraceDepth * 2);  // 收集更多帧，后续再限制输出
        
        for (int i = 0; i < maxIterations && frameCount < maxStackDepth - 1; i++) {
            // 验证帧指针的有效性
            if (currentFP == 0 || 
                (stackBottom > 0 && currentFP < stackBottom) ||
                (stackTop > 0 && currentFP > stackTop) ||
                currentFP == lastFP ||
                (lastFP > 0 && currentFP <= lastFP) ||  // 帧指针应该向上增长
                (lastFP > 0 && currentFP > lastFP + 0x10000)) {  // 帧指针增长不应该超过64KB
                consecutiveFailures++;
                if (consecutiveFailures >= maxConsecutiveFailures) {
                    break;
                }
                continue;
            }
            
            // 读取返回地址和上一个帧指针（arm64 堆栈帧布局：FP -> [prev FP, return address]）
            struct {
                uintptr_t prevFP;
                uintptr_t returnAddr;
            } stackFrame;
            
            vm_size_t bytesRead = 0;
            kr = vm_read_overwrite(mach_task_self(),
                                   (vm_address_t)currentFP,
                                   sizeof(stackFrame),
                                   (vm_address_t)&stackFrame,
                                   &bytesRead);
            
            if (kr == KERN_SUCCESS && bytesRead == sizeof(stackFrame)) {
                consecutiveFailures = 0;  // 重置失败计数
                
                // 验证返回地址的有效性
                if (stackFrame.returnAddr != 0 && 
                    stackFrame.returnAddr != (uintptr_t)0x0 &&
                    stackFrame.returnAddr != (uintptr_t)0x1 &&
                    (stackFrame.returnAddr & 0x1) == 0) {  // 地址应该是偶数（对齐）
                    callstack[frameCount++] = (void *)stackFrame.returnAddr;
                }
                
                uintptr_t prevFP = stackFrame.prevFP;
                
                // 验证上一个帧指针的有效性
                if (prevFP == 0 || 
                    prevFP == currentFP || 
                    prevFP <= currentFP ||
                    (stackBottom > 0 && prevFP < stackBottom) ||
                    (stackTop > 0 && prevFP > stackTop) ||
                    prevFP > currentFP + 0x10000) {
                    break;
                }
                
                lastFP = currentFP;
                currentFP = prevFP;
            } else {
                consecutiveFailures++;
                if (consecutiveFailures >= maxConsecutiveFailures) {
                    break;
                }
                // 尝试继续，可能只是这个地址无法读取
                if (lastFP > 0) {
                    currentFP = lastFP + 0x10;  // 尝试跳过这个地址
                } else {
                    break;
                }
            }
        }
    }
#elif defined(__x86_64__) || defined(__i386__)
    // x86_64 架构的处理
    _STRUCT_X86_THREAD_STATE64 state;
    mach_msg_type_number_t stateCount = x86_THREAD_STATE64_COUNT;
    kr = thread_get_state(mainThread, x86_THREAD_STATE64, (thread_state_t)&state, &stateCount);
    
    if (kr == KERN_SUCCESS) {
        uintptr_t pc = (uintptr_t)state.__rip;
        uintptr_t sp = (uintptr_t)state.__rsp;
        uintptr_t fp = (uintptr_t)state.__rbp;
        
        if (pc != 0) {
            callstack[frameCount++] = (void *)pc;
        }
        
        uintptr_t currentFP = fp;
        uintptr_t lastFP = 0;
        int consecutiveFailures = 0;
        const int maxConsecutiveFailures = 3;
        int maxIterations = MIN(maxStackDepth - 1, (int)self.config.stackTraceDepth * 2);
        
        for (int i = 0; i < maxIterations && frameCount < maxStackDepth - 1; i++) {
            if (currentFP == 0 || currentFP == lastFP || (lastFP > 0 && currentFP <= lastFP)) {
                consecutiveFailures++;
                if (consecutiveFailures >= maxConsecutiveFailures) {
                    break;
                }
                continue;
            }
            
            // x86_64 堆栈帧布局：RBP -> [prev RBP, return address]
            struct {
                uintptr_t prevRBP;
                uintptr_t returnAddr;
            } stackFrame;
            
            vm_size_t bytesRead = 0;
            kr = vm_read_overwrite(mach_task_self(),
                                   (vm_address_t)currentFP,
                                   sizeof(stackFrame),
                                   (vm_address_t)&stackFrame,
                                   &bytesRead);
            
            if (kr == KERN_SUCCESS && bytesRead == sizeof(stackFrame)) {
                consecutiveFailures = 0;
                
                if (stackFrame.returnAddr != 0 && 
                    stackFrame.returnAddr != (uintptr_t)0x0 &&
                    stackFrame.returnAddr != (uintptr_t)0x1 &&
                    (stackFrame.returnAddr & 0x1) == 0) {
                    callstack[frameCount++] = (void *)stackFrame.returnAddr;
                }
                
                uintptr_t prevRBP = stackFrame.prevRBP;
                if (prevRBP == 0 || prevRBP == currentFP || prevRBP <= currentFP || prevRBP >= currentFP + 0x10000) {
                    break;
                }
                
                lastFP = currentFP;
                currentFP = prevRBP;
            } else {
                consecutiveFailures++;
                if (consecutiveFailures >= maxConsecutiveFailures) {
                    break;
                }
                if (lastFP > 0) {
                    currentFP = lastFP + 0x10;
                } else {
                    break;
                }
            }
        }
    }
#else
    // 不支持的平台
    vm_deallocate(mach_task_self(), (vm_address_t)threads, threadCount * sizeof(thread_t));
    return @[];
#endif
    
    // 释放线程数组
    vm_deallocate(mach_task_self(), (vm_address_t)threads, threadCount * sizeof(thread_t));
    
    // 符号化每个地址，使用配置的堆栈深度限制输出
    int outputLimit = MIN(frameCount, (int)self.config.stackTraceDepth);
    for (int i = 0; i < outputLimit; i++) {
        Dl_info info;
        if (dladdr(callstack[i], &info) != 0) {
            NSString *imageName = @"unknown";
            NSString *symbolName = @"unknown";
            uintptr_t offset = 0;
            uintptr_t address = (uintptr_t)callstack[i];
            
            // 获取镜像名称
            if (info.dli_fname) {
                NSString *fname = [NSString stringWithCString:info.dli_fname encoding:NSUTF8StringEncoding];
                imageName = [fname lastPathComponent];
            }
            
            // 获取符号名称和偏移量
            if (info.dli_sname) {
                symbolName = [NSString stringWithCString:info.dli_sname encoding:NSUTF8StringEncoding];
                if (info.dli_saddr) {
                    offset = address - (uintptr_t)info.dli_saddr;
                } else {
                    // 如果没有符号地址，尝试计算相对于镜像基址的偏移
                    if (info.dli_fbase) {
                        offset = address - (uintptr_t)info.dli_fbase;
                    }
                }
            } else {
                // 如果没有符号名，至少显示相对于镜像基址的偏移
                if (info.dli_fbase) {
                    offset = address - (uintptr_t)info.dli_fbase;
                    symbolName = @"<unknown symbol>";
                }
            }
            
            // 格式化输出：索引、镜像名、地址、符号名、偏移量
            NSString *frameString = [NSString stringWithFormat:@"%d  %@  0x%lx  %@ + %lu", 
                                     i, imageName, (unsigned long)address, symbolName, (unsigned long)offset];
            [stackFrames addObject:frameString];
        } else {
            // 即使 dladdr 失败，也记录地址信息
            NSString *frameString = [NSString stringWithFormat:@"%d  unknown  0x%lx", 
                                     i, (unsigned long)(uintptr_t)callstack[i]];
            [stackFrames addObject:frameString];
        }
    }
    
    // 如果收集到的帧数超过输出限制，添加提示信息
    if (frameCount > outputLimit) {
        [stackFrames addObject:[NSString stringWithFormat:@"... (还有 %d 帧未显示，总共收集到 %d 帧)", 
                                 frameCount - outputLimit, frameCount]];
    }
    
    if (stackFrames.count > 0) {
        NSString *stackString = [stackFrames componentsJoinedByString:@"\n"];
        NSString *formatted = [self formatStackTrace:stackString];
        return @[[NSString stringWithFormat:@"Main Thread:\n%@", formatted]];
    }
    
    return @[];
}

- (NSString *)formatStackTrace:(NSString *)stackTrace {
    NSArray<NSString *> *lines = [stackTrace componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]];
    NSMutableArray<NSString *> *formattedLines = [NSMutableArray array];
    
    for (NSString *line in lines) {
        NSString *trimmed = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if (trimmed.length == 0) {
            continue;
        }
        
        // 解析堆栈行
        NSDictionary *frame = [self parseStackFrame:line];
        if (frame) {
            // 尝试符号化
            NSDictionary *symbolicated = [self symbolicateFrame:frame];
            [formattedLines addObject:[self formatFrame:symbolicated]];
        } else {
            // 如果解析失败，保留原始行
            [formattedLines addObject:line];
        }
    }
    
    return [formattedLines componentsJoinedByString:@"\n"];
}

- (NSDictionary *)parseStackFrame:(NSString *)line {
    NSString *trimmed = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    if (trimmed.length == 0) {
        return nil;
    }
    
    NSArray<NSString *> *components = [trimmed componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    NSMutableArray<NSString *> *filteredComponents = [NSMutableArray array];
    for (NSString *component in components) {
        if (component.length > 0) {
            [filteredComponents addObject:component];
        }
    }
    
    if (filteredComponents.count < 3) {
        return nil;
    }
    
    // 解析索引
    NSInteger frameIndex = [filteredComponents[0] integerValue];
    
    // 解析镜像名
    NSString *imageName = filteredComponents[1];
    
    // 解析地址
    uint64_t address = 0;
    NSString *symbol = nil;
    int64_t offset = 0;
    NSString *file = nil;
    NSInteger lineNumber = 0;
    
    // 查找地址（格式：0x...）
    for (NSString *component in filteredComponents) {
        if ([component hasPrefix:@"0x"]) {
            NSString *hexString = [component substringFromIndex:2];
            NSScanner *scanner = [NSScanner scannerWithString:hexString];
            [scanner scanHexLongLong:&address];
            break;
        }
    }
    
    // 解析符号和偏移量
    NSRange plusRange = [trimmed rangeOfString:@"+"];
    if (plusRange.location != NSNotFound) {
        NSRange addressRange = [trimmed rangeOfString:@"0x"];
        if (addressRange.location != NSNotFound) {
            NSInteger symbolStart = addressRange.location + addressRange.length + 16;
            NSInteger symbolEnd = plusRange.location;
            if (symbolStart < symbolEnd) {
                symbol = [[trimmed substringWithRange:NSMakeRange(symbolStart, symbolEnd - symbolStart)]
                          stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
            }
        }
        
        NSString *afterPlus = [trimmed substringFromIndex:plusRange.location + plusRange.length];
        NSArray<NSString *> *afterPlusComponents = [afterPlus componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if (afterPlusComponents.count > 0) {
            offset = [afterPlusComponents[0] integerValue];
        }
    }
    
    // 解析文件名和行号（格式：file.swift:123）
    NSRange parenRange = [trimmed rangeOfString:@"("];
    if (parenRange.location != NSNotFound) {
        NSString *fileInfo = [trimmed substringFromIndex:parenRange.location + 1];
        NSRange colonRange = [fileInfo rangeOfString:@":"];
        if (colonRange.location != NSNotFound) {
            file = [fileInfo substringToIndex:colonRange.location];
            NSString *lineString = [[fileInfo substringFromIndex:colonRange.location + 1]
                                    componentsSeparatedByString:@")"][0];
            lineNumber = [lineString integerValue];
        }
    }
    
    return @{
        @"index": @(frameIndex),
        @"imageName": imageName ?: @"",
        @"address": @(address),
        @"symbol": symbol ?: [NSNull null],
        @"offset": @(offset),
        @"file": file ?: [NSNull null],
        @"line": @(lineNumber)
    };
}

- (NSDictionary *)symbolicateFrame:(NSDictionary *)frame {
    NSNumber *addressNumber = frame[@"address"];
    if (!addressNumber || addressNumber.unsignedLongLongValue == 0) {
        return frame;
    }
    
    uint64_t address = addressNumber.unsignedLongLongValue;
    Dl_info info;
    int result = dladdr((void *)(uintptr_t)address, &info);
    
    if (result != 0) {
        NSMutableDictionary *symbolicated = [frame mutableCopy];
        
        // 获取符号名（优先使用 dladdr 的结果）
        if (info.dli_sname) {
            NSString *sname = [NSString stringWithCString:info.dli_sname encoding:NSUTF8StringEncoding];
            if (sname && sname.length > 0) {
                symbolicated[@"symbol"] = sname;
            }
        }
        
        // 如果没有符号名，尝试从镜像基址计算偏移
        if (!symbolicated[@"symbol"] || [symbolicated[@"symbol"] isEqual:@"unknown"]) {
            if (info.dli_fbase) {
                uint64_t imageOffset = address - (uint64_t)(uintptr_t)info.dli_fbase;
                symbolicated[@"symbol"] = [NSString stringWithFormat:@"<image offset: 0x%llx>", imageOffset];
            }
        }
        
        // 获取镜像文件名（优先使用 dladdr 的结果）
        if (info.dli_fname) {
            NSString *fname = [NSString stringWithCString:info.dli_fname encoding:NSUTF8StringEncoding];
            if (fname && fname.length > 0) {
                NSString *imageName = [fname lastPathComponent];
                // 如果原字典中已有镜像名，优先使用原字典中的（可能更准确）
                if (!symbolicated[@"imageName"] || [symbolicated[@"imageName"] isEqual:@"unknown"]) {
                    symbolicated[@"imageName"] = imageName;
                }
                symbolicated[@"file"] = imageName;
            }
        }
        
        // 计算偏移量（优先使用符号地址）
        if (info.dli_saddr) {
            uint64_t symbolAddr = (uint64_t)(uintptr_t)info.dli_saddr;
            int64_t offset = (int64_t)address - (int64_t)symbolAddr;
            symbolicated[@"offset"] = @(offset);
        } else if (info.dli_fbase) {
            // 如果没有符号地址，使用镜像基址计算偏移
            uint64_t imageOffset = address - (uint64_t)(uintptr_t)info.dli_fbase;
            symbolicated[@"offset"] = @((int64_t)imageOffset);
        }
        
        return symbolicated;
    }
    
    // 如果 dladdr 失败，尝试使用原字典中的信息
    return frame;
}

- (NSString *)formatFrame:(NSDictionary *)frame {
    NSInteger index = [frame[@"index"] integerValue];
    NSString *imageName = frame[@"imageName"];
    id symbolObj = frame[@"symbol"];
    NSNumber *offset = frame[@"offset"];
    id fileObj = frame[@"file"];
    NSNumber *line = frame[@"line"];
    
    NSMutableString *result = [NSMutableString stringWithFormat:@"%ld  %@", (long)index, imageName];
    
    if (symbolObj && ![symbolObj isKindOfClass:[NSNull class]] && [symbolObj isKindOfClass:[NSString class]]) {
        NSString *symbol = (NSString *)symbolObj;
        [result appendFormat:@"  %@", symbol];
        if (offset && offset.longLongValue > 0) {
            [result appendFormat:@" + %lld", offset.longLongValue];
        }
    } else {
        NSNumber *address = frame[@"address"];
        [result appendFormat:@"  0x%llx", address.unsignedLongLongValue];
    }
    
    if (fileObj && ![fileObj isKindOfClass:[NSNull class]] && [fileObj isKindOfClass:[NSString class]] && line && line.integerValue > 0) {
        NSString *file = (NSString *)fileObj;
        [result appendFormat:@" (%@:%ld)", file, (long)line.integerValue];
    }
    
    return result;
}

- (NSString *)beautifyStackTrace:(NSString *)stackTrace {
    NSString *formatted = [self formatStackTrace:stackTrace];
    NSArray<NSString *> *lines = [formatted componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]];
    
    NSMutableArray<NSString *> *beautified = [NSMutableArray array];
    [beautified addObject:@"═══════════════════════════════════════"];
    [beautified addObject:@"           堆栈追踪信息"];
    [beautified addObject:@"═══════════════════════════════════════"];
    [beautified addObject:@""];
    
    NSString *bundleIdentifier = [[NSBundle mainBundle] bundleIdentifier] ?: @"";
    
    for (NSString *line in lines) {
        NSString *trimmed = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if (trimmed.length == 0) {
            continue;
        }
        
        // 高亮应用代码（非系统框架）
        if ([line containsString:bundleIdentifier] ||
            (![line containsString:@"UIKit"] && ![line containsString:@"Foundation"] && ![line containsString:@"Swift"])) {
            [beautified addObject:[NSString stringWithFormat:@"👉 %@", line]];
        } else {
            [beautified addObject:[NSString stringWithFormat:@"   %@", line]];
        }
    }
    
    [beautified addObject:@""];
    [beautified addObject:@"═══════════════════════════════════════"];
    
    return [beautified componentsJoinedByString:@"\n"];
}

- (NSArray<NSString *> *)extractKeyFrames:(NSString *)stackTrace {
    NSString *formatted = [self formatStackTrace:stackTrace];
    NSArray<NSString *> *lines = [formatted componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]];
    
    NSMutableArray<NSString *> *keyFrames = [NSMutableArray array];
    NSString *bundleIdentifier = [[NSBundle mainBundle] bundleIdentifier] ?: @"";
    
    for (NSString *line in lines) {
        NSString *trimmed = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if (trimmed.length == 0) {
            continue;
        }
        
        // 保留应用代码相关的堆栈帧
        if ([trimmed containsString:bundleIdentifier] ||
            (![trimmed containsString:@"UIKit"] &&
             ![trimmed containsString:@"Foundation"] &&
             ![trimmed containsString:@"Swift"] &&
             ![trimmed containsString:@"libsystem"] &&
             ![trimmed containsString:@"libobjc"] &&
             ![trimmed containsString:@"libdispatch"])) {
            [keyFrames addObject:trimmed];
        }
    }
    
    return keyFrames;
}

@end

