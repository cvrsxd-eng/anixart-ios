//
//  ReleaseTableViewCell.h
//  anixart-ios
//
//  Created by Toilettrauma on 16.04.2025.
//

#ifndef ReleaseTableViewCell_h
#define ReleaseTableViewCell_h

#import <UIKit/UIKit.h>
#import "LibanixartApi.h"

@interface ReleaseTableViewCell : UITableViewCell

+(NSString*)getIdentifier;
+(UIColor*)getBadgeColor:(double)rating;

-(instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuse_identifier;

-(void)configure:(anixart::Release::Ptr)release menu:(UIMenu*)menu;
-(void)showEpisode:(NSString*)episode time:(NSString*)time;
@end
#endif
