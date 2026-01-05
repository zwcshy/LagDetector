//
//  ViewController.m
//  LagDectorDemo
//
//  Created by yangcong on 2026/1/5.
//

#import "ViewController.h"

@interface ViewController ()

@end

@implementation ViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];
    // Do any additional setup after loading the view.
}

- (void)touchesBegan:(NSSet *)touches withEvent:(UIEvent *)event {
    [super touchesBegan:touches withEvent:event];
    [self createLargeObject];
}

/**
 模拟创建巨大数据结构（对应Swift createLargeObject）
 申请10MB数据并填充内容
 */
- (void)createLargeObject {
    
    // 申请100MB可变数据（1024*1024*10 字节）
    NSUInteger dataSize = 1024 * 1024 * 10;
    NSMutableData *data = [NSMutableData dataWithLength:dataSize];
    
    // 填充数据，模拟耗时操作（遍历每个字节并追加内容）
    for (NSInteger i = 0; i < data.length; i++) {
        UInt8 byteValue = (UInt8)(i % 256);
        [data appendBytes:&byteValue length:1];
    }
    
    // 打印数据大小（单位：MB）
    NSLog(@"Created large data object: %lu MB", (unsigned long)(data.length / 1024 / 1024));
}


@end
