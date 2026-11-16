/* Exact float32 vector / float64 scalar kernels for existing target ranking
 * and presentation loops. No simulation quotas, clock, RNG or visibility policy. */
#include "gdextension_interface.h"
#include <stddef.h>
#include <stdint.h>
#include <math.h>
#include <string.h>
#include <float.h>
#include <stdlib.h>
#if defined(__FAST_MATH__) || (defined(__FINITE_MATH_ONLY__) && __FINITE_MATH_ONLY__ > 0)
#error Strict floating point is required
#endif
#pragma STDC FP_CONTRACT OFF
_Static_assert(sizeof(float)==4 && FLT_MANT_DIG==24 && sizeof(double)==8, "Godot standard precision required");

typedef union { max_align_t align; unsigned char bytes[64]; } Builtin;
typedef struct { float x,y; } V2;
typedef struct { float r,g,b,a; } C4;
typedef struct { V2 x,y,origin; } T2;
typedef struct { GDExtensionObjectPtr owner; } Instance;
typedef struct {
    GDExtensionPtrConstructor make;
    GDExtensionPtrDestructor drop;
    GDExtensionPtrBuiltInMethod size,resize;
    GDExtensionVariantFromTypeConstructorFunc from;
    GDExtensionVariantGetInternalPtrFunc inside;
} Type;
static Type arr,vecs,cols,reals,ints,bytes,doubles;
static GDExtensionClassLibraryPtr library;
static GDExtensionInterfaceMemAlloc alloc_mem;
static GDExtensionInterfaceMemFree free_mem;
static GDExtensionInterfaceStringNameNewWithUtf8Chars name_new;
static GDExtensionInterfaceStringNewWithUtf8Chars string_new;
static GDExtensionPtrDestructor name_drop,string_drop;
static GDExtensionInterfaceVariantGetType type_of;
static GDExtensionInterfaceVariantDestroy var_drop;
static GDExtensionInterfaceVariantNewNil var_nil;
static GDExtensionInterfaceVariantGetNamed named;
static GDExtensionInterfaceVariantGet var_get;
static GDExtensionInterfaceVariantSetNamed set_named;
static GDExtensionPtrUtilityFunction engine_exp;
static GDExtensionInterfaceArrayOperatorIndexConst arr_at;
static GDExtensionInterfacePackedVector2ArrayOperatorIndex vec_at;
static GDExtensionInterfacePackedVector2ArrayOperatorIndexConst vec_const;
static GDExtensionInterfacePackedColorArrayOperatorIndex col_at;
static GDExtensionInterfacePackedColorArrayOperatorIndexConst col_const;
static GDExtensionInterfacePackedFloat32ArrayOperatorIndexConst real_const;
static GDExtensionInterfacePackedFloat32ArrayOperatorIndex real_at;
static GDExtensionInterfacePackedInt32ArrayOperatorIndexConst int_const;
static GDExtensionInterfacePackedInt32ArrayOperatorIndex int_at;
static GDExtensionInterfacePackedByteArrayOperatorIndex byte_at;
static GDExtensionInterfacePackedFloat64ArrayOperatorIndex double_at;
static GDExtensionInterfaceVariantGetObjectInstanceId object_id;
static GDExtensionInterfaceObjectGetInstanceFromId object_from_id;
static GDExtensionInterfaceObjectCastTo object_cast;
static GDExtensionPtrBuiltInMethod arr_append;
static GDExtensionPtrBuiltInMethod dictionary_erase;
static GDExtensionVariantGetInternalPtrFunc in_dictionary;
static GDExtensionVariantFromTypeConstructorFunc from_name;
static GDExtensionVariantFromTypeConstructorFunc from_int,from_float;
static GDExtensionVariantFromTypeConstructorFunc from_vec;
static GDExtensionVariantGetInternalPtrFunc in_int,in_float,in_bool,in_vec;
static GDExtensionVariantGetInternalPtrFunc in_transform,in_rid;
static GDExtensionVariantGetInternalPtrFunc in_color;
static GDExtensionVariantGetInternalPtrFunc in_string;
static GDExtensionPtrOperatorEvaluator string_equal;
static GDExtensionInterfaceClassdbConstructObject2 construct;
static GDExtensionInterfaceObjectDestroy destroy;
static GDExtensionInterfaceObjectSetInstance set_instance;
static GDExtensionInterfaceObjectMethodBindPtrcall ptrcall;
static GDExtensionInterfaceClassdbRegisterExtensionClass4 register_class;
static GDExtensionInterfaceClassdbRegisterExtensionClassMethod register_method;
static GDExtensionInterfaceClassdbUnregisterExtensionClass unregister_class;
static GDExtensionMethodBindPtr notification;
static GDExtensionMethodBindPtr node_transform,rs_bone,rs_base,rs_attach;
static GDExtensionMethodBindPtr node_position,node_rotation;
static GDExtensionMethodBindPtr node_get_position,node_get_rotation;
static GDExtensionMethodBindPtr image_data,image_set,image_width,image_height,image_format;
static GDExtensionPtrBuiltInMethod vector_rotated;
static GDExtensionObjectPtr rendering_server;
static GDExtensionObjectPtr geometry_server;
static GDExtensionMethodBindPtr geometry_inside,geometry_closest;
static void *node2d_tag;
static void *image_tag;
static Builtin class_name,parent_name,fields[12];
static Builtin rank_fields[12],friendly_string,shield_string;
enum { SF_CLOCK,SF_POSE_CLOCK,SF_CUE_AGE,SF_HOLD,SF_CUE_CD,SF_SHOCK,SF_RECOIL,SF_RECOIL_V,SF_LEAN,SF_LEAN_V,SF_FLASH,SF_PEAK,SF_REST,SF_OFFSET,SF_VELOCITY,SF_MARGIN,SF_PUSH,SF_PULL,SF_PUSH_V,SF_PUSH_BEND,SF_PUSH_BEND_V,SF_PUSH_AGE,SF_PUSH_DIRECTION,SF_PUSH_SOFTNESS,SF_COUNT };
static Builtin soft_fields[SF_COUNT];
static Builtin attachment_fields[3];
enum { HP,DAMAGEABLE,ROLE,WARP,CLOAKED,STUN,GUNS,ID,CLASS,SHIELD,MAX_SHIELD,MAX_HP };
enum { POSITION,CLOCK,HEAD_TIME,POINTS,TIMES,CURSOR,COUNT,MAX_DISTANCE,FRIENDLY,RADIUS,LIFE,PHASE };

static int64_t length(const Type *t,GDExtensionConstTypePtr p) {
    int64_t n=0;t->size((void*)p,NULL,&n,0);return n;
}
static void make_array(const Type *t,Builtin *p,int64_t n) {
    t->make(p,NULL);
    if(n){const GDExtensionConstTypePtr a[]={&n};int64_t error=0;t->resize(p,a,&error,1);}
}
static void append(GDExtensionTypePtr result,GDExtensionConstVariantPtr value) {
    const GDExtensionConstTypePtr a[]={value};arr_append(result,a,NULL,1);
}
static void append_packed(GDExtensionTypePtr result,const Type *t,Builtin *p) {
    Builtin v;t->from(&v,p);append(result,&v);var_drop(&v);t->drop(p);
}
static void append_number(GDExtensionTypePtr result,double value,int integer) {
    Builtin v;
    if(integer){int64_t n=(int64_t)value;from_int(&v,&n);}else from_float(&v,&value);
    append(result,&v);var_drop(&v);
}
static int number(GDExtensionConstVariantPtr v,double *out) {
    if(type_of(v)==GDEXTENSION_VARIANT_TYPE_FLOAT)*out=*(double*)in_float((void*)v);
    else if(type_of(v)==GDEXTENSION_VARIANT_TYPE_INT)*out=(double)*(int64_t*)in_int((void*)v);
    else return 0;
    return isfinite(*out);
}
static int boolean(GDExtensionConstVariantPtr v,int *out) {
    if(type_of(v)!=GDEXTENSION_VARIANT_TYPE_BOOL)return 0;
    *out=!!*(GDExtensionBool*)in_bool((void*)v);return 1;
}
static int field(GDExtensionConstVariantPtr state,int index,Builtin *out) {
    GDExtensionBool ok=0;named(state,&fields[index],out,&ok);return ok;
}
static int scalar(GDExtensionConstVariantPtr state,int index,double *out) {
    Builtin v;int ok=field(state,index,&v)&&number(&v,out);var_drop(&v);return ok;
}
static V2 add(V2 a,V2 b){return (V2){a.x+b.x,a.y+b.y};}
static V2 sub(V2 a,V2 b){return (V2){a.x-b.x,a.y-b.y};}
static V2 mul(V2 a,float b){return (V2){a.x*b,a.y*b};}
static V2 divide(V2 a,float b){return (V2){a.x/b,a.y/b};}
static float squared(V2 a){return a.x*a.x+a.y*a.y;}
static float magnitude(V2 a){return sqrtf(squared(a));}
static V2 limited(V2 a,float limit){float n=magnitude(a);return n>0 && n>limit?mul(divide(a,n),limit):a;}
static double clampd(double v,double lo,double hi){return v<lo?lo:(v>hi?hi:v);}
static V2 lerpv(V2 a,V2 b,double weight){return add(a,mul(sub(b,a),(float)weight));}
static int finite_v(V2 v){return isfinite(v.x)&&isfinite(v.y);}

static void trail(GDExtensionConstTypePtr input,GDExtensionTypePtr result,int path_only) {
    if(length(&arr,input)!=(path_only?2:4))return;
    GDExtensionConstVariantPtr state=arr_at(input,0);
    if(type_of(state)!=GDEXTENSION_VARIANT_TYPE_DICTIONARY)return;
    double scale=1,limit;int larva=0;
    if(path_only){if(!number(arr_at(input,1),&limit))return;}
    else if(!number(arr_at(input,1),&scale)||!number(arr_at(input,2),&limit)||!boolean(arr_at(input,3),&larva))return;
    double clock,head_time,cursor_value,count_value,maximum,radius,life,phase;
    if(!scalar(state,CLOCK,&clock)||!scalar(state,HEAD_TIME,&head_time)||!scalar(state,CURSOR,&cursor_value)||
       !scalar(state,COUNT,&count_value)||!scalar(state,MAX_DISTANCE,&maximum))return;
    if(!path_only&&(!scalar(state,RADIUS,&radius)||!scalar(state,LIFE,&life)||!scalar(state,PHASE,&phase)))return;
    if(cursor_value<0||cursor_value>=14||count_value<0||count_value>14)return;
    int cursor=(int)cursor_value,count=(int)count_value;
    Builtin values[4];int ok=1;
    const int wanted[]={POSITION,POINTS,TIMES,FRIENDLY};
    for(int i=0;i<4;i++)ok=field(state,wanted[i],&values[i])&&ok;
    int friendly=0;
    ok=ok&&type_of(&values[0])==GDEXTENSION_VARIANT_TYPE_VECTOR2&&
       type_of(&values[1])==GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR2_ARRAY&&
       type_of(&values[2])==GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY&&boolean(&values[3],&friendly);
    V2 points[15];float ages[15];int point_count=1;double distance=0;
    if(ok){
        memcpy(&points[0],in_vec(&values[0]),sizeof(V2));
        ok=finite_v(points[0])&&length(&vecs,vecs.inside(&values[1]))==14&&length(&reals,reals.inside(&values[2]))==14;
        if(ok){
            const V2 *history=(const V2*)vec_const(vecs.inside(&values[1]),0);
            const float *times=real_const(reals.inside(&values[2]),0);
            ages[0]=(float)fmax(0,clock-head_time);
            if(limit>=0)maximum=fmin(limit,maximum);
            if(ages[0]<.20){
                for(int i=0;i<count;i++){
                    int index=(cursor+14-1-i)%14;V2 point=history[index];
                    if(!finite_v(point)||!isfinite(times[index])){ok=0;break;}
                    double age=fmax(0,clock-(double)times[index]);
                    double segment=(double)magnitude(sub(points[point_count-1],point));
                    if(segment<.001)continue;
                    double fraction=fmin(1,(maximum-distance)/segment);
                    if(age>.20)fraction=fmin(fraction,fmax(0,(.20-(double)ages[point_count-1])/fmax(.00001,age-(double)ages[point_count-1])));
                    if(fraction<=0)break;
                    points[point_count]=lerpv(points[point_count-1],point,fraction);
                    ages[point_count]=(float)((double)ages[point_count-1]+(age-(double)ages[point_count-1])*fraction);
                    point_count++;distance+=segment*fraction;
                    if(fraction<.9999)break;
                }
            }
        }
    }
    for(int i=0;i<4;i++)var_drop(&values[i]);
    if(!ok)return;
    if(path_only){
        Builtin out_points,out_ages;make_array(&vecs,&out_points,point_count);make_array(&reals,&out_ages,point_count);
        memcpy(vec_at(&out_points,0),points,point_count*sizeof(V2));memcpy(real_at(&out_ages,0),ages,point_count*sizeof(float));
        append_packed(result,&vecs,&out_points);append_packed(result,&reals,&out_ages);append_number(result,distance,0);return;
    }
    int segments=distance<.1?0:(point_count-1<7?point_count-1:7);
    Builtin vertices,colors;int64_t n=segments?(segments+1)*3:0;
    make_array(&vecs,&vertices,n);make_array(&cols,&colors,n);
    if(segments){
        V2 *vp=(V2*)vec_at(&vertices,0);C4 *cp=(C4*)col_at(&colors,0);
        double width=(larva?2.6:3.6)*clampd(radius/4,1,1.8)*scale;
        if(!friendly)width=1.9*scale;
        double fade=clampd(life/.16,0,1);V2 previous=points[0];
        for(int i=0;i<=segments;i++){
            int index=(int)((double)i*(point_count-1)/segments);
            int next=(int)((double)(i+1<segments?i+1:segments)*(point_count-1)/segments);
            V2 tangent=sub(points[next],previous);
            if(squared(tangent)<.00001)tangent=(V2){-1,0};
            float len=magnitude(tangent);V2 normalized=divide(tangent,len);
            V2 normal=divide(mul((V2){normalized.y,-normalized.x},(float)width),16);
            C4 encoded={(float)(.5+(double)normal.x),(float)(.5+(double)normal.y),(float)phase,(float)(clampd(1-(double)ages[index]/.20,0,1)*fade)};
            for(int bank=0;bank<3;bank++){vp[i*3+bank]=points[index];cp[i*3+bank]=encoded;}
            previous=points[index];
        }
    }
    append_packed(result,&vecs,&vertices);append_packed(result,&cols,&colors);append_number(result,segments,1);
}

static double lattice_core(const V2 *rest,V2 *offsets,V2 *velocities,V2 elastic,double h,int held,double peak,double margin,int certificate,double maximum) {
    V2 previous[15];memcpy(previous,offsets,sizeof(previous));
    double maximum_squared=0;
    if(!held){
        float damping=(float)exp(-(double)elastic.y*h);
        for(int i=0;i<15;i++){
            V2 coupling={0,0};
            if(i>=3)coupling=add(coupling,sub(previous[i-3],previous[i]));
            if(i+3<15)coupling=add(coupling,sub(previous[i+3],previous[i]));
            V2 force=add(mul(mul(previous[i],-1),elastic.x),mul(coupling,22));
            V2 velocity=mul(add(velocities[i],mul(force,(float)h)),damping);
            V2 offset=add(previous[i],mul(velocity,(float)h));
            if((double)magnitude(offset)>maximum){offset=limited(offset,(float)maximum);velocity=mul(velocity,.4f);}
            velocities[i]=velocity;offsets[i]=offset;
            peak=fmax(peak,(double)magnitude(offset));maximum_squared=fmax(maximum_squared,(double)squared(offset));
        }
    }
    if(!(certificate&&!held&&maximum_squared<margin)){
        for(int row=0;row<5;row++){
            int middle=row*3+1;V2 center=add(rest[middle],offsets[middle]);
            for(int side=-1;side<=1;side+=2){
                int i=middle+side;double minimum=fabs((double)rest[i].x-rest[middle].x)*.32;
                V2 p=add(rest[i],offsets[i]);
                if(((double)p.x-center.x)*side<minimum){
                    offsets[i].x=(float)((double)center.x+side*minimum-rest[i].x);
                    velocities[i].x=(float)((double)velocities[i].x*.25);
                }
            }
        }
        for(int row=0;row<4;row++)for(int column=0;column<3;column++){
            int i=row*3+column,j=i+3;
            double minimum=((double)rest[j].y-rest[i].y)*.38;
            double gap=((double)rest[j].y+offsets[j].y)-((double)rest[i].y+offsets[i].y);
            if(gap<minimum){double correction=(minimum-gap)*.5;
                offsets[i].y=(float)((double)offsets[i].y-correction);offsets[j].y=(float)((double)offsets[j].y+correction);
                velocities[i].y=(float)((double)velocities[i].y*.4);velocities[j].y=(float)((double)velocities[j].y*.4);
            }
        }
        for(int i=0;i<15;i++)offsets[i]=limited(offsets[i],(float)maximum);
    }
    return peak;
}

static void lattice(GDExtensionConstTypePtr input,GDExtensionTypePtr result) {
    if(length(&arr,input)!=10)return;
    const V2 *src[3];
    for(int i=0;i<3;i++){
        GDExtensionConstVariantPtr v=arr_at(input,i);
        if(type_of(v)!=GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR2_ARRAY||length(&vecs,vecs.inside((void*)v))!=15)return;
        src[i]=(const V2*)vec_const(vecs.inside((void*)v),0);
        for(int j=0;j<15;j++)if(!finite_v(src[i][j]))return;
    }
    GDExtensionConstVariantPtr e=arr_at(input,3);
    if(type_of(e)!=GDEXTENSION_VARIANT_TYPE_VECTOR2)return;
    V2 elastic;memcpy(&elastic,in_vec((void*)e),sizeof(V2));
    double h,peak,margin,maximum;int held,certificate;
    if(!number(arr_at(input,4),&h)||!boolean(arr_at(input,5),&held)||!number(arr_at(input,6),&peak)||
       !number(arr_at(input,7),&margin)||!boolean(arr_at(input,8),&certificate)||!number(arr_at(input,9),&maximum)||
       !finite_v(elastic)||h<0||h>.15||maximum<=0)return;
    const V2 *rest=src[0];V2 offsets[15],velocities[15];
    memcpy(offsets,src[1],sizeof(offsets));memcpy(velocities,src[2],sizeof(velocities));
    peak=lattice_core(rest,offsets,velocities,elastic,h,held,peak,margin,certificate,maximum);
    Builtin out_offset,out_velocity;make_array(&vecs,&out_offset,15);make_array(&vecs,&out_velocity,15);
    memcpy(vec_at(&out_offset,0),offsets,sizeof(offsets));memcpy(vec_at(&out_velocity,0),velocities,sizeof(velocities));
    append_packed(result,&vecs,&out_offset);append_packed(result,&vecs,&out_velocity);append_number(result,peak,0);
}

static int soft_get(GDExtensionConstVariantPtr state,int field_index,Builtin *value){GDExtensionBool valid=0;named(state,&soft_fields[field_index],value,&valid);return valid;}
static int soft_number(GDExtensionConstVariantPtr state,int field_index,double *out){Builtin value;int ok=soft_get(state,field_index,&value)&&number(&value,out);var_drop(&value);return ok;}
static void soft_put_float(GDExtensionVariantPtr state,int field_index,double value){Builtin v;from_float(&v,&value);GDExtensionBool valid=0;set_named(state,&soft_fields[field_index],&v,&valid);var_drop(&v);}
static void soft_put_vec(GDExtensionVariantPtr state,int field_index,V2 value){Builtin v;from_vec(&v,&value);GDExtensionBool valid=0;set_named(state,&soft_fields[field_index],&v,&valid);var_drop(&v);}
static void soft_put_array(GDExtensionVariantPtr state,int field_index,const V2 *value){Builtin data,v;make_array(&vecs,&data,15);memcpy(vec_at(&data,0),value,15*sizeof(V2));vecs.from(&v,&data);GDExtensionBool valid=0;set_named(state,&soft_fields[field_index],&v,&valid);var_drop(&v);vecs.drop(&data);}
static double exact_exp(double x){double value;const GDExtensionConstTypePtr args[]={&x};engine_exp(&value,args,1);return value;}
static void soft_step(GDExtensionConstTypePtr input,GDExtensionTypePtr result){
    int64_t input_size=length(&arr,input);
    if((input_size!=7&&input_size!=8)||type_of(arr_at(input,0))!=GDEXTENSION_VARIANT_TYPE_DICTIONARY||type_of(arr_at(input,1))!=GDEXTENSION_VARIANT_TYPE_VECTOR2)return;
    GDExtensionVariantPtr state=(GDExtensionVariantPtr)arr_at(input,0);V2 elastic;memcpy(&elastic,in_vec((void*)arr_at(input,1)),8);
    double dt,maximum;int inactive,active,certificate;
    if(!finite_v(elastic)||!number(arr_at(input,2),&dt)||!boolean(arr_at(input,3),&inactive)||!boolean(arr_at(input,4),&active)||!boolean(arr_at(input,5),&certificate)||!number(arr_at(input,6),&maximum)||maximum<=0)return;
    Builtin optional;int pulling=soft_get(state,SF_PULL,&optional);var_drop(&optional);if(pulling)return;
    int pushing=soft_get(state,SF_PUSH,&optional);var_drop(&optional);int push_active=pushing;
    double push_speed=0,drag=0,max_speed=0,stop_speed=0,push_strain=0,push_velocity=0,push_bend=0,push_bend_velocity=0,push_age=0;
    if(pushing){
        if(input_size!=8||type_of(arr_at(input,7))!=GDEXTENSION_VARIANT_TYPE_ARRAY)return;
        GDExtensionTypePtr context=arr.inside((void*)arr_at(input,7));
        if(length(&arr,context)!=4||type_of(arr_at(context,0))!=GDEXTENSION_VARIANT_TYPE_VECTOR2||!number(arr_at(context,1),&drag)||!number(arr_at(context,2),&max_speed)||!number(arr_at(context,3),&stop_speed)||max_speed<=0)return;
        V2 velocity=*(V2*)in_vec((void*)arr_at(context,0));if(!finite_v(velocity))return;push_speed=magnitude(velocity);
        if(!soft_number(state,SF_PUSH,&push_strain)||!soft_number(state,SF_PUSH_V,&push_velocity)||!soft_number(state,SF_PUSH_BEND,&push_bend)||!soft_number(state,SF_PUSH_BEND_V,&push_bend_velocity)||!soft_number(state,SF_PUSH_AGE,&push_age))return;
    }
    double remaining=clampd(dt,0,.15),clock,pose_clock,cue_age;
    if(!soft_number(state,SF_CLOCK,&clock)||!soft_number(state,SF_POSE_CLOCK,&pose_clock)||!soft_number(state,SF_CUE_AGE,&cue_age))return;
    if(remaining<=.00001){append_number(result,1,1);return;}
    if(inactive&&!pushing){
        while(remaining>.00001){double h=fmin(remaining,1.0/120.0);clock+=h;pose_clock+=h;cue_age+=h;remaining-=h;}
        soft_put_float(state,SF_CLOCK,clock);soft_put_float(state,SF_POSE_CLOCK,pose_clock);soft_put_float(state,SF_CUE_AGE,cue_age);append_number(result,1,1);return;
    }
    double hold,cooldown,shock,lean,lean_velocity,flash,peak,margin;
    if(!soft_number(state,SF_HOLD,&hold)||!soft_number(state,SF_CUE_CD,&cooldown)||!soft_number(state,SF_SHOCK,&shock)||!soft_number(state,SF_LEAN,&lean)||!soft_number(state,SF_LEAN_V,&lean_velocity)||!soft_number(state,SF_FLASH,&flash)||!soft_number(state,SF_PEAK,&peak)||!soft_number(state,SF_MARGIN,&margin))return;
    V2 recoil,recoil_velocity,*vectors[]={&recoil,&recoil_velocity};
    for(int i=0;i<2;i++){
        Builtin v;int ok=soft_get(state,SF_RECOIL+i,&v)&&type_of(&v)==GDEXTENSION_VARIANT_TYPE_VECTOR2;
        if(ok)memcpy(vectors[i],in_vec(&v),8);var_drop(&v);if(!ok||!finite_v(*vectors[i]))return;
    }
    V2 rest[15],offsets[15],velocities[15],*arrays[]={rest,offsets,velocities};
    for(int i=0;i<3;i++){
        Builtin v;int ok=soft_get(state,SF_REST+i,&v)&&type_of(&v)==GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR2_ARRAY;
        if(ok)ok=length(&vecs,vecs.inside(&v))==15;
        if(ok)memcpy(arrays[i],vec_const(vecs.inside(&v),0),15*sizeof(V2));var_drop(&v);if(!ok)return;
        for(int j=0;j<15;j++)if(!finite_v(arrays[i][j]))return;
    }
    double push_elapsed=0;
    while(remaining>.00001){
        double h=fmin(remaining,1.0/120.0);int held=hold>0;
        if(push_active){
            double speed=push_speed*exact_exp(-drag*push_elapsed),target=clampd(speed/max_speed,0,1)*.24;
            push_velocity=(push_velocity+(target-push_strain)*190*h)*exact_exp(-7*h);push_strain=clampd(push_strain+push_velocity*h,-.24,.28);
            push_bend_velocity=(push_bend_velocity-push_bend*135*h)*exact_exp(-5.5*h);push_bend=clampd(push_bend+push_bend_velocity*h,-.22,.22);push_age+=h;
            if(speed<stop_speed&&fabs(push_strain)<.001&&fabs(push_velocity)<.01&&fabs(push_bend)<.001&&fabs(push_bend_velocity)<.01)push_active=0;
        }
        push_elapsed+=h;
        if(active)peak=lattice_core(rest,offsets,velocities,elastic,h,held,peak,margin,certificate,maximum);
        clock+=h;pose_clock+=h*(held?.12:1.0);hold=fmax(0,hold-h);cue_age+=h;cooldown=fmax(0,cooldown-h);
        if(!held){
            shock*=exact_exp(-11*h);
            recoil_velocity=mul(sub(recoil_velocity,mul(mul(recoil,180),(float)h)),(float)exact_exp(-13*h));
            recoil=limited(add(recoil,mul(recoil_velocity,(float)h)),.23f);
            lean_velocity=(lean_velocity-lean*200*h)*exact_exp(-14*h);lean=clampd(lean+lean_velocity*h,-.25,.25);
        }
        flash=fmax(0,flash-h);remaining-=h;
    }
    if(active){soft_put_array(state,SF_OFFSET,offsets);soft_put_array(state,SF_VELOCITY,velocities);soft_put_float(state,SF_PEAK,peak);}
    soft_put_float(state,SF_CLOCK,clock);soft_put_float(state,SF_POSE_CLOCK,pose_clock);soft_put_float(state,SF_CUE_AGE,cue_age);
    soft_put_float(state,SF_HOLD,hold);soft_put_float(state,SF_CUE_CD,cooldown);soft_put_float(state,SF_SHOCK,shock);soft_put_float(state,SF_LEAN,lean);soft_put_float(state,SF_LEAN_V,lean_velocity);soft_put_float(state,SF_FLASH,flash);
    soft_put_vec(state,SF_RECOIL,recoil);soft_put_vec(state,SF_RECOIL_V,recoil_velocity);
    if(pushing){
        if(push_active){soft_put_float(state,SF_PUSH,push_strain);soft_put_float(state,SF_PUSH_V,push_velocity);soft_put_float(state,SF_PUSH_BEND,push_bend);soft_put_float(state,SF_PUSH_BEND_V,push_bend_velocity);soft_put_float(state,SF_PUSH_AGE,push_age);}
        else{const int removed[]={SF_PUSH_DIRECTION,SF_PUSH_SOFTNESS,SF_PUSH,SF_PUSH_V,SF_PUSH_BEND,SF_PUSH_BEND_V,SF_PUSH_AGE};for(int i=0;i<7;i++){Builtin key;from_name(&key,&soft_fields[removed[i]]);const GDExtensionConstTypePtr args[]={&key};GDExtensionBool erased=0;dictionary_erase(in_dictionary(state),args,&erased,1);var_drop(&key);}}
    }
    append_number(result,1,1);
}

static T2 product(T2 a,T2 b) {
    T2 r;
    r.x=(V2){a.x.x*b.x.x+a.y.x*b.x.y,a.x.y*b.x.x+a.y.y*b.x.y};
    r.y=(V2){a.x.x*b.y.x+a.y.x*b.y.y,a.x.y*b.y.x+a.y.y*b.y.y};
    r.origin=(V2){(a.x.x*b.origin.x+a.y.x*b.origin.y)+a.origin.x,(a.x.y*b.origin.x+a.y.y*b.origin.y)+a.origin.y};
    return r;
}
static int finite_t(T2 t){return finite_v(t.x)&&finite_v(t.y)&&finite_v(t.origin);}
static void upload_palettes(GDExtensionConstTypePtr input,GDExtensionTypePtr result) {
    int64_t packets=length(&arr,input);if(packets>512)return;
    for(int64_t packet=0;packet<packets;packet++){
        GDExtensionConstVariantPtr value=arr_at(input,packet);
        if(type_of(value)!=GDEXTENSION_VARIANT_TYPE_ARRAY)return;
        GDExtensionTypePtr data=arr.inside((void*)value);
        if(length(&arr,data)!=6)return;
        const GDExtensionVariantType types[]={GDEXTENSION_VARIANT_TYPE_RID,GDEXTENSION_VARIANT_TYPE_ARRAY,GDEXTENSION_VARIANT_TYPE_ARRAY,GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY,GDEXTENSION_VARIANT_TYPE_TRANSFORM2D,GDEXTENSION_VARIANT_TYPE_RID};
        for(int i=0;i<6;i++)if(type_of(arr_at(data,i))!=types[i])return;
        uint64_t skeleton,canvas;T2 base;
        memcpy(&skeleton,in_rid((void*)arr_at(data,0)),8);memcpy(&canvas,in_rid((void*)arr_at(data,5)),8);
        memcpy(&base,in_transform((void*)arr_at(data,4)),sizeof(T2));
        GDExtensionTypePtr proxies=arr.inside((void*)arr_at(data,1));GDExtensionTypePtr inverse=arr.inside((void*)arr_at(data,2));
        GDExtensionTypePtr parent_array=ints.inside((void*)arr_at(data,3));
        int64_t count=length(&arr,proxies);
        if(!skeleton||!canvas||!finite_t(base)||count<=0||count>256||length(&arr,inverse)!=count||length(&ints,parent_array)!=count)return;
        const int32_t *parents=int_const(parent_array,0);
        T2 globals[256],palette[256];
        for(int64_t i=0;i<count;i++){
            GDExtensionConstVariantPtr bone=arr_at(proxies,i),rest=arr_at(inverse,i);
            if(type_of(bone)!=GDEXTENSION_VARIANT_TYPE_OBJECT||type_of(rest)!=GDEXTENSION_VARIANT_TYPE_TRANSFORM2D||parents[i]< -1||parents[i]>=i)return;
            GDExtensionObjectPtr object=object_from_id(object_id(bone));
            if(!object||!object_cast(object,node2d_tag))return;
            T2 local,bind;ptrcall(node_transform,object,NULL,&local);memcpy(&bind,in_transform((void*)rest),sizeof(T2));
            if(!finite_t(local)||!finite_t(bind))return;
            globals[i]=parents[i]<0?local:product(globals[parents[i]],local);
            palette[i]=product(globals[i],bind);
        }
        const GDExtensionConstTypePtr base_args[]={&skeleton,&base};ptrcall(rs_base,rendering_server,base_args,NULL);
        for(int64_t i=0;i<count;i++){
            const GDExtensionConstTypePtr args[]={&skeleton,&i,&palette[i]};ptrcall(rs_bone,rendering_server,args,NULL);
        }
        const GDExtensionConstTypePtr attach_args[]={&canvas,&skeleton};ptrcall(rs_attach,rendering_server,attach_args,NULL);
    }
    append_number(result,(double)packets,1);
}

/* Full skeleton matrices share one RGBAF upload and are consumed in the
 * ordinary mesh draw pass. This avoids a separate deformation pass per skin. */
static void image_payload(GDExtensionConstTypePtr input,GDExtensionTypePtr result,int stamp) {
    if(length(&arr,input)!=2||type_of(arr_at(input,0))!=GDEXTENSION_VARIANT_TYPE_OBJECT||type_of(arr_at(input,1))!=GDEXTENSION_VARIANT_TYPE_ARRAY)return;
    GDExtensionObjectPtr image=object_from_id(object_id(arr_at(input,0)));
    if(!image||!object_cast(image,image_tag))return;
    int64_t width=0,height=0,format=0;
    ptrcall(image_width,image,NULL,&width);ptrcall(image_height,image,NULL,&height);ptrcall(image_format,image,NULL,&format);
    if(width!=(stamp?5:32)||height!=(stamp?4096:768)||format!=11)return;
    Builtin payload;bytes.make(&payload,NULL);ptrcall(image_data,image,NULL,&payload);
    if(length(&bytes,&payload)!=width*height*16){bytes.drop(&payload);return;}
    C4 *pixels=(C4*)byte_at(&payload,0);
    GDExtensionTypePtr commands=arr.inside((void*)arr_at(input,1));int64_t count=length(&arr,commands);
    int ok=count<=8192;
    for(int64_t command=0;ok&&command<count;command++){
        GDExtensionConstVariantPtr value=arr_at(commands,command);
        if(type_of(value)!=GDEXTENSION_VARIANT_TYPE_ARRAY){ok=0;break;}
        GDExtensionTypePtr data=arr.inside((void*)value);
        if(length(&arr,data)!=(stamp?7:6)){ok=0;break;}
        double slot_number;if(!number(arr_at(data,0),&slot_number)||slot_number<0||slot_number>=height||floor(slot_number)!=slot_number){ok=0;break;}
        int64_t slot=(int64_t)slot_number;
        if(stamp){
            if(type_of(arr_at(data,1))!=GDEXTENSION_VARIANT_TYPE_VECTOR2||type_of(arr_at(data,2))!=GDEXTENSION_VARIANT_TYPE_VECTOR2||type_of(arr_at(data,4))!=GDEXTENSION_VARIANT_TYPE_COLOR||type_of(arr_at(data,6))!=GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR2_ARRAY){ok=0;break;}
            double angle,visible_width;
            if(!number(arr_at(data,3),&angle)||!number(arr_at(data,5),&visible_width)){ok=0;break;}
            V2 at,extent;C4 tint;memcpy(&at,in_vec((void*)arr_at(data,1)),8);memcpy(&extent,in_vec((void*)arr_at(data,2)),8);memcpy(&tint,in_color((void*)arr_at(data,4)),16);
            GDExtensionTypePtr uv_array=vecs.inside((void*)arr_at(data,6));
            if(!finite_v(at)||!finite_v(extent)||length(&vecs,uv_array)!=4){ok=0;break;}
            const V2 *uv=(const V2*)vec_const(uv_array,0);
            V2 p[4];V2 factors[]={{-.5f,-.5f},{(float)(visible_width-.5),-.5f},{(float)(visible_width-.5),.5f},{-.5f,.5f}};
            for(int i=0;i<4;i++){
                V2 local={factors[i].x*extent.x,factors[i].y*extent.y},rotated;
                const GDExtensionConstTypePtr args[]={&angle};vector_rotated(&local,args,&rotated,1);p[i]=add(at,rotated);
            }
            pixels[slot*width]=(C4){p[0].x,p[0].y,p[1].x,p[1].y};
            pixels[slot*width+1]=(C4){p[2].x,p[2].y,p[3].x,p[3].y};
            pixels[slot*width+2]=(C4){uv[0].x,uv[0].y,uv[1].x,uv[1].y};
            pixels[slot*width+3]=(C4){uv[2].x,uv[2].y,uv[3].x,uv[3].y};pixels[slot*width+4]=tint;
        }else{
            double segments_number;int friendly;
            if(type_of(arr_at(data,1))!=GDEXTENSION_VARIANT_TYPE_VECTOR2||!number(arr_at(data,2),&segments_number)||segments_number<0||segments_number>7||floor(segments_number)!=segments_number||!boolean(arr_at(data,3),&friendly)||type_of(arr_at(data,4))!=GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR2_ARRAY||type_of(arr_at(data,5))!=GDEXTENSION_VARIANT_TYPE_PACKED_COLOR_ARRAY){ok=0;break;}
            V2 head;memcpy(&head,in_vec((void*)arr_at(data,1)),8);if(!finite_v(head)){ok=0;break;}
            int segments=(int)segments_number;
            GDExtensionTypePtr vertices=vecs.inside((void*)arr_at(data,4)),colors=cols.inside((void*)arr_at(data,5));
            int64_t n=length(&vecs,vertices);
            if(n&&(!segments||n!=(segments+1)*3||length(&cols,colors)!=n)){ok=0;break;}
            pixels[slot*width]=(C4){head.x,head.y,(float)segments,(float)friendly};
            if(n){
                const V2 *vp=(const V2*)vec_const(vertices,0);const C4 *cp=(const C4*)col_const(colors,0);
                for(int i=0;i<=segments;i++){
                    V2 at=vp[i*3];C4 encoded=cp[i*3];
                    pixels[slot*width+4+i*2]=(C4){at.x,at.y,encoded.r,encoded.g};
                    pixels[slot*width+5+i*2]=(C4){encoded.b,encoded.a,0,0};
                }
            }
        }
    }
    if(ok){GDExtensionBool mipmaps=0;const GDExtensionConstTypePtr args[]={&width,&height,&mipmaps,&format,&payload};ptrcall(image_set,image,args,NULL);append_number(result,count,1);}
    bytes.drop(&payload);
}

static V2 components(V2 a,V2 b){return (V2){a.x*b.x,a.y*b.y};}
/* Full illustrated stroke tessellation. All source points, UVs, colors and
 * triangles survive in their original order; only the arithmetic moves here. */
static void stroke_geometry(GDExtensionConstTypePtr input,GDExtensionTypePtr result){
    if(length(&arr,input)!=7||type_of(arr_at(input,0))!=GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR2_ARRAY||type_of(arr_at(input,2))!=GDEXTENSION_VARIANT_TYPE_COLOR||type_of(arr_at(input,3))!=GDEXTENSION_VARIANT_TYPE_PACKED_COLOR_ARRAY)return;
    GDExtensionTypePtr source=vecs.inside((void*)arr_at(input,0)),ink=cols.inside((void*)arr_at(input,3));
    int64_t n=length(&vecs,source),colors_count=length(&cols,ink);double width;
    if(n<2||n>4096||colors_count>4096||!number(arr_at(input,1),&width)||width<=0)return;
    C4 color=*(C4*)in_color((void*)arr_at(input,2));if(!isfinite(color.r)||!isfinite(color.g)||!isfinite(color.b)||!isfinite(color.a))return;
    V2 region_position,region_size,atlas_size,*vectors[]={&region_position,&region_size,&atlas_size};
    for(int i=0;i<3;i++){if(type_of(arr_at(input,4+i))!=GDEXTENSION_VARIANT_TYPE_VECTOR2)return;memcpy(vectors[i],in_vec((void*)arr_at(input,4+i)),8);if(!finite_v(*vectors[i]))return;}
    if(atlas_size.x==0||atlas_size.y==0)return;
    const V2 *points=vec_const(source,0);const C4 *colors=colors_count?col_const(ink,0):NULL;double distance=0;
    for(int64_t i=0;i<n;i++){if(!finite_v(points[i]))return;if(i)distance+=(double)magnitude(sub(points[i-1],points[i]));}
    for(int64_t i=0;i<colors_count;i++)if(!isfinite(colors[i].r)||!isfinite(colors[i].g)||!isfinite(colors[i].b)||!isfinite(colors[i].a))return;
    if(distance<.0001){append_number(result,0,1);return;}
    Builtin vertices,uv,output_colors,indices;make_array(&vecs,&vertices,n*2);make_array(&vecs,&uv,n*2);make_array(&cols,&output_colors,n*2);make_array(&ints,&indices,(n-1)*6);
    V2 *vp=vec_at(&vertices,0),*uvp=vec_at(&uv,0);C4 *cp=col_at(&output_colors,0);int32_t *ip=int_at(&indices,0);double travelled=0;
    for(int64_t i=0;i<n;i++){
        if(i)travelled+=(double)magnitude(sub(points[i-1],points[i]));
        V2 axis=sub(points[i+1<n?i+1:n-1],points[i?i-1:0]);if(squared(axis)<.000001)axis=(V2){1,0};
        V2 unit=divide(axis,magnitude(axis));V2 normal=mul(mul((V2){unit.y,-unit.x},(float)width),.85f);
        for(int bank=0;bank<2;bank++){
            vp[i*2+bank]=add(points[i],mul(normal,bank?1:-1));
            V2 coord=add(region_position,components((V2){(float)(travelled/distance),(float)bank},region_size));
            uvp[i*2+bank]=(V2){coord.x/atlas_size.x,coord.y/atlas_size.y};
            cp[i*2+bank]=colors_count?colors[i<colors_count?i:colors_count-1]:color;
        }
        if(i){int32_t first=(int32_t)(i-1)*2;int32_t six[]={first,first+1,first+2,first+1,first+3,first+2};memcpy(ip+(i-1)*6,six,sizeof(six));}
    }
    append_packed(result,&ints,&indices);append_packed(result,&vecs,&vertices);append_packed(result,&cols,&output_colors);append_packed(result,&vecs,&uv);
}
static float dot(V2 a,V2 b){return a.x*b.x+a.y*b.y;}
static V2 rotate_vector(V2 value,double angle){V2 result;const GDExtensionConstTypePtr args[]={&angle};vector_rotated(&value,args,&result,1);return result;}
typedef struct {int active;V2 axis,normal;double strain,bend,age;} Deformation;
static int read_deformation(GDExtensionConstVariantPtr input,double heading,Deformation *out){
    memset(out,0,sizeof(*out));if(type_of(input)!=GDEXTENSION_VARIANT_TYPE_ARRAY)return 0;
    GDExtensionTypePtr data=arr.inside((void*)input);int64_t size=length(&arr,data);if(!size)return 1;
    if(size!=5||type_of(arr_at(data,0))!=GDEXTENSION_VARIANT_TYPE_VECTOR2)return 0;
    double strain,softness,bend,age;if(!number(arr_at(data,1),&strain)||!number(arr_at(data,2),&softness)||!number(arr_at(data,3),&bend)||!number(arr_at(data,4),&age))return 0;
    V2 direction;memcpy(&direction,in_vec((void*)arr_at(data,0)),8);if(!finite_v(direction))return 0;
    out->active=1;out->axis=rotate_vector(direction,-heading);out->normal=(V2){out->axis.y,-out->axis.x};out->strain=strain*softness;out->bend=bend*softness;out->age=age;return 1;
}
static V2 deform_point(Deformation d,V2 point,V2 center,double softness,int pull){
    if(!d.active)return point;
    V2 delta=sub(point,center);double along=(double)dot(delta,d.axis),across=(double)dot(delta,d.normal);
    V2 deformation=mul(sub(mul(mul(d.axis,(float)along),(float)d.strain),mul(mul(mul(d.normal,(float)across),(float)d.strain),pull?.38f:.45f)),(float)((pull?.6:.55)+(1-(pull?.6:.55))*softness));
    V2 wave;
    if(pull)wave=mul(mul(mul(mul(d.normal,(float)sin(along*4.5-d.age*15)),(float)fabs(d.strain)),.30f),(float)softness);
    else wave=mul(mul(d.normal,(float)(sin(along*4.0-d.age*10.0)*d.bend+along*d.bend*.55)),(float)softness);
    return add(point,limited(add(deformation,wave),pull?.42f:.24f));
}
static void body_pose(GDExtensionConstTypePtr input,GDExtensionTypePtr result){
    int64_t inputs=length(&arr,input);if(inputs!=15&&inputs!=16)return;
    const V2 *rest,*offset;
    for(int i=0;i<2;i++)if(type_of(arr_at(input,i))!=GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR2_ARRAY||length(&vecs,vecs.inside((void*)arr_at(input,i)))!=15)return;
    rest=(const V2*)vec_const(vecs.inside((void*)arr_at(input,0)),0);offset=(const V2*)vec_const(vecs.inside((void*)arr_at(input,1)),0);
    if(type_of(arr_at(input,2))!=GDEXTENSION_VARIANT_TYPE_VECTOR2||type_of(arr_at(input,7))!=GDEXTENSION_VARIANT_TYPE_VECTOR2)return;
    V2 aspect,push;memcpy(&aspect,in_vec((void*)arr_at(input,2)),8);memcpy(&push,in_vec((void*)arr_at(input,7)),8);
    if(!finite_v(aspect)||!finite_v(push))return;
    double t,gait,walk,death,shock,push_bend,pull_bend,heading;int beetle;
    if(!number(arr_at(input,3),&t)||!number(arr_at(input,4),&gait)||!number(arr_at(input,5),&walk)||!number(arr_at(input,6),&death)||!number(arr_at(input,8),&shock)||!number(arr_at(input,9),&push_bend)||!number(arr_at(input,10),&pull_bend)||!boolean(arr_at(input,11),&beetle)||!number(arr_at(input,14),&heading))return;
    Deformation pushing,pulling;if(!read_deformation(arr_at(input,12),heading,&pushing)||!read_deformation(arr_at(input,13),heading,&pulling))return;
    V2 positions[15];double rotations[15];V2 *pout=positions;double *rout=rotations;
    V2 side={push.y,-push.x},center=components((V2){0,rest[7].y},aspect);
    double squeeze=fmin(.26,shock*.20),softness=0,row_spin=0;V2 row_sway={0,0};
    for(int i=0;i<15;i++){
        if(!finite_v(rest[i])||!finite_v(offset[i]))return;
        double y=(double)rest[i].y;
        if(i%3==0||rest[i].y!=rest[i-1].y){
            double belly=clampd(((double)(i/3)/4.0-.10)/(.5-.10),0,1);belly=belly*belly*(3-2*belly);softness=.22+(1.0-.22)*belly;
            row_sway=mul((V2){(float)(sin(t*4.2-y*3.2)*.038),(float)(cos(t*3.7-y*2.8)*.027)},(float)belly);
            row_sway=add(row_sway,mul(mul((V2){(float)(sin(gait-y*4.0)*.025),(float)(cos(gait*2-y*3.5)*.018)},(float)belly),(float)walk));
            if(beetle)row_sway=mul(row_sway,.65f);
            row_spin=sin(t*4.5-y*3.5)*.032+sin(gait-y*3.5)*.025*walk;
        }
        V2 collapse=mul(mul((V2){(float)((double)rest[i].x*.18),(float)(-y*.42)},(float)clampd(death/.28,0,1)),(float)softness);
        V2 p=components(add(add(add(rest[i],mul(offset[i],(float)softness)),row_sway),collapse),aspect),delta=sub(p,center);
        V2 base=add(sub(p,mul(mul(mul(push,dot(delta,push)),(float)squeeze),(float)softness)),mul(mul(mul(mul(side,dot(delta,side)),(float)squeeze),.30f),(float)softness));
        V2 deformed=deform_point(pushing,base,center,softness,0);deformed=deform_point(pulling,deformed,center,softness,1);
        pout[i]=(pushing.active||pulling.active)?add(base,limited(sub(deformed,base),pulling.active?.44f:.32f)):base;
        /* The original += reads Node2D's float32 angle after each setter. */
        double rotation=(double)(float)((row_spin+(double)offset[i].x*.25)*softness);
        if(push_bend!=0)rotation=(double)(float)(rotation+push_bend*softness*.6);
        if(pull_bend!=0)rotation=(double)(float)(rotation+pull_bend*softness*sin(y*3)*.7);
        rout[i]=rotation;
    }
    if(inputs==16){
        if(type_of(arr_at(input,15))!=GDEXTENSION_VARIANT_TYPE_ARRAY)return;
        GDExtensionTypePtr bones=arr.inside((void*)arr_at(input,15));if(length(&arr,bones)!=15)return;
        GDExtensionObjectPtr objects[15];
        for(int i=0;i<15;i++){
            GDExtensionConstVariantPtr value=arr_at(bones,i);if(type_of(value)!=GDEXTENSION_VARIANT_TYPE_OBJECT)return;
            objects[i]=object_from_id(object_id(value));if(!objects[i]||!object_cast(objects[i],node2d_tag))return;
        }
        for(int i=0;i<15;i++){
            const GDExtensionConstTypePtr p[]={&positions[i]},r[]={&rotations[i]};ptrcall(node_position,objects[i],p,NULL);ptrcall(node_rotation,objects[i],r,NULL);
        }
        append_number(result,1,1);
    }else{
        Builtin position_array,rotation_array;make_array(&vecs,&position_array,15);make_array(&doubles,&rotation_array,15);
        memcpy(vec_at(&position_array,0),positions,sizeof(positions));memcpy(double_at(&rotation_array,0),rotations,sizeof(rotations));
        append_packed(result,&vecs,&position_array);append_packed(result,&doubles,&rotation_array);
    }
}

static int rank_field(GDExtensionConstVariantPtr state,int index,Builtin *out){GDExtensionBool ok=0;named(state,&rank_fields[index],out,&ok);return ok;}
static int rank_number(GDExtensionConstVariantPtr state,int index,double *out,double fallback,int optional){
    Builtin v;int found=rank_field(state,index,&v);int ok=found?number(&v,out):optional;var_drop(&v);if(!found)*out=fallback;return ok;
}
static int rank_boolean(GDExtensionConstVariantPtr state,int index,int *out,int optional){
    Builtin v;int found=rank_field(state,index,&v);int ok=found?boolean(&v,out):optional;var_drop(&v);if(!found)*out=0;return ok;
}
static int equal_string(GDExtensionConstVariantPtr value,Builtin *expected){
    if(type_of(value)!=GDEXTENSION_VARIANT_TYPE_STRING)return 0;
    GDExtensionBool equal=0;string_equal(in_string((void*)value),expected,&equal);return equal;
}
static int actor_shielded(GDExtensionConstVariantPtr actor,GDExtensionConstVariantPtr catalog,int *out){
    double stun;if(!rank_number(actor,STUN,&stun,0,0))return 0;*out=0;if(stun>0)return 1;
    Builtin guns;int ok=rank_field(actor,GUNS,&guns)&&type_of(&guns)==GDEXTENSION_VARIANT_TYPE_ARRAY;
    if(ok){
        GDExtensionTypePtr gun_array=arr.inside(&guns);int64_t count=length(&arr,gun_array);
        for(int64_t i=0;ok&&!*out&&i<count;i++){
            GDExtensionConstVariantPtr gun=arr_at(gun_array,i);if(type_of(gun)!=GDEXTENSION_VARIANT_TYPE_DICTIONARY){ok=0;break;}
            Builtin id,asset,kind;int has_id=rank_field(gun,ID,&id);GDExtensionBool found=0;
            if(!has_id||type_of(&id)!=GDEXTENSION_VARIANT_TYPE_STRING){var_drop(&id);ok=0;break;}
            var_get(catalog,&id,&asset,&found);var_drop(&id);
            if(found&&type_of(&asset)==GDEXTENSION_VARIANT_TYPE_DICTIONARY){
                int has_class=rank_field(&asset,CLASS,&kind);
                if(has_class&&equal_string(&kind,&shield_string)){
                    double maximum,current;ok=rank_number(&asset,MAX_SHIELD,&maximum,0,0)&&rank_number(gun,SHIELD,&current,maximum,1);if(ok&&current>0)*out=1;
                }
                var_drop(&kind);
            }
            var_drop(&asset);
        }
    }
    var_drop(&guns);return ok;
}
typedef struct {double score;int64_t index;int shielded;} Ranked;
static int compare_rank(const void *left,const void *right){
    const Ranked *a=left,*b=right;
    if(a->score<b->score)return -1;if(a->score>b->score)return 1;
    return a->index<b->index?-1:(a->index>b->index?1:0);
}
static void target_rank(GDExtensionConstTypePtr input,GDExtensionTypePtr result){
    if(length(&arr,input)!=6||type_of(arr_at(input,0))!=GDEXTENSION_VARIANT_TYPE_ARRAY||type_of(arr_at(input,1))!=GDEXTENSION_VARIANT_TYPE_VECTOR2||type_of(arr_at(input,4))!=GDEXTENSION_VARIANT_TYPE_DICTIONARY)return;
    double reach,mode_number;int prioritize;
    if(!number(arr_at(input,2),&reach)||!number(arr_at(input,3),&mode_number)||mode_number<0||mode_number>3||!boolean(arr_at(input,5),&prioritize))return;
    int mode=(int)mode_number;V2 at;memcpy(&at,in_vec((void*)arr_at(input,1)),8);if(!finite_v(at))return;
    GDExtensionTypePtr candidates=arr.inside((void*)arr_at(input,0));int64_t source_count=length(&arr,candidates);if(source_count>100000)return;
    Ranked *ranked=source_count?alloc_mem(sizeof(Ranked)*(size_t)source_count):NULL;if(source_count&&!ranked)return;
    int ok=1;int64_t count=0;double reach_squared=reach*reach;
    for(int64_t i=0;ok&&i<source_count;i++){
        GDExtensionConstVariantPtr actor=arr_at(candidates,i);if(type_of(actor)!=GDEXTENSION_VARIANT_TYPE_DICTIONARY){ok=0;break;}
        double hp,warp;int damageable,cloaked;
        if(!rank_number(actor,HP,&hp,0,0)||!rank_boolean(actor,DAMAGEABLE,&damageable,0)){ok=0;break;}if(hp<=0||!damageable)continue;
        Builtin role;ok=rank_field(actor,ROLE,&role)&&type_of(&role)==GDEXTENSION_VARIANT_TYPE_STRING;int friendly=equal_string(&role,&friendly_string);var_drop(&role);if(!ok)break;if(friendly)continue;
        if(!rank_number(actor,WARP,&warp,0,1)||!rank_boolean(actor,CLOAKED,&cloaked,1)){ok=0;break;}if(warp>0||cloaked)continue;
        Builtin position;ok=field(actor,POSITION,&position)&&type_of(&position)==GDEXTENSION_VARIANT_TYPE_VECTOR2;
        V2 p={0,0};if(ok)memcpy(&p,in_vec(&position),8);var_drop(&position);if(!ok||!finite_v(p)){ok=0;break;}
        double value=(double)squared(sub(at,p));if(value>=reach_squared)continue;
        int shielded=0;if(prioritize&&!actor_shielded(actor,arr_at(input,4),&shielded)){ok=0;break;}
        if(mode>=2&&!rank_number(actor,MAX_HP,&value,0,0)){ok=0;break;}
        ranked[count++]=(Ranked){(mode==1||mode==2)?-value:value,i,shielded};
    }
    if(ok){
        if(count>1)qsort(ranked,(size_t)count,sizeof(Ranked),compare_rank);
        Builtin all,shielded;make_array(&arr,&all,0);make_array(&arr,&shielded,0);
        for(int64_t i=0;i<count;i++){GDExtensionConstVariantPtr actor=arr_at(candidates,ranked[i].index);append(&all,actor);if(ranked[i].shielded)append(&shielded,actor);}
        append_packed(result,&arr,&all);append_packed(result,&arr,&shielded);
    }
    if(ranked)free_mem(ranked);
}

static void surface_point(GDExtensionConstTypePtr input,GDExtensionTypePtr result){
    if(length(&arr,input)!=4)return;
    V2 point,push,aspect;V2 *values[]={&point,&push,&aspect};
    for(int i=0;i<3;i++){
        if(type_of(arr_at(input,i))!=GDEXTENSION_VARIANT_TYPE_VECTOR2)return;
        memcpy(values[i],in_vec((void*)arr_at(input,i)),8);if(!finite_v(*values[i]))return;
    }
    if(aspect.x==0||aspect.y==0||type_of(arr_at(input,3))!=GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR2_ARRAY)return;
    GDExtensionTypePtr border=vecs.inside((void*)arr_at(input,3));int64_t count=length(&vecs,border);if(count<=0||count>65536)return;
    const V2 *points=(const V2*)vec_const(border,0);for(int64_t i=0;i<count;i++)if(!finite_v(points[i]))return;
    V2 uv=mul(add((V2){point.x/aspect.x,point.y/aspect.y},(V2){1,1}),.5f);GDExtensionBool inside=0;
    const GDExtensionConstTypePtr inside_args[]={&uv,border};ptrcall(geometry_inside,geometry_server,inside_args,&inside);
    if(inside)point=sub(point,mul(push,.5f));
    V2 closest={0,0};double distance=INFINITY;
    for(int64_t i=0;i<count;i++){
        V2 a=components(sub(mul(points[i],2),(V2){1,1}),aspect),b=components(sub(mul(points[(i+1)%count],2),(V2){1,1}),aspect),p;
        const GDExtensionConstTypePtr args[]={&point,&a,&b};ptrcall(geometry_closest,geometry_server,args,&p);
        double candidate=(double)squared(sub(p,point));if(candidate<distance){closest=p;distance=candidate;}
    }
    Builtin v;from_vec(&v,&closest);append(result,&v);var_drop(&v);
}

static int get_named_value(GDExtensionConstVariantPtr state,Builtin *key,Builtin *out);
static void attachment_poses(GDExtensionConstTypePtr input,GDExtensionTypePtr result){
    if(length(&arr,input)!=4)return;
    for(int i=0;i<4;i++)if(type_of(arr_at(input,i))!=GDEXTENSION_VARIANT_TYPE_ARRAY)return;
    GDExtensionTypePtr bones=arr.inside((void*)arr_at(input,0));int64_t bone_count=length(&arr,bones);
    if(bone_count<1||bone_count>64)return;
    V2 positions[64],output[64];double rotations[64];GDExtensionObjectPtr targets[64];int total=0;
    for(int64_t i=0;i<bone_count;i++){
        GDExtensionConstVariantPtr value=arr_at(bones,i);if(type_of(value)!=GDEXTENSION_VARIANT_TYPE_OBJECT)return;
        GDExtensionObjectPtr node=object_from_id(object_id(value));if(!node||!object_cast(node,node2d_tag))return;
        ptrcall(node_get_position,node,NULL,&positions[i]);ptrcall(node_get_rotation,node,NULL,&rotations[i]);if(!finite_v(positions[i])||!isfinite(rotations[i]))return;
    }
    for(int group=1;group<4;group++){
        GDExtensionTypePtr items=arr.inside((void*)arr_at(input,group));int64_t count=length(&arr,items);if(count+total>64)return;
        for(int64_t i=0;i<count;i++){
            GDExtensionConstVariantPtr item=arr_at(items,i);if(type_of(item)!=GDEXTENSION_VARIANT_TYPE_DICTIONARY)return;
            Builtin values[3];int ok=1;for(int j=0;j<3;j++)ok=get_named_value(item,&attachment_fields[j],&values[j])&&ok;
            ok=ok&&type_of(&values[0])==GDEXTENSION_VARIANT_TYPE_OBJECT&&type_of(&values[1])==GDEXTENSION_VARIANT_TYPE_ARRAY&&type_of(&values[2])==GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR2_ARRAY;
            V2 sum={0,0};
            if(ok){
                targets[total]=object_from_id(object_id(&values[0]));ok=targets[total]&&object_cast(targets[total],node2d_tag);
                GDExtensionTypePtr weights=arr.inside(&values[1]),offsets=vecs.inside(&values[2]);int64_t weights_count=length(&arr,weights);
                ok=ok&&weights_count<=64&&length(&vecs,offsets)==weights_count;
                const V2 *displacements=weights_count?vec_const(offsets,0):NULL;
                for(int64_t j=0;ok&&j<weights_count;j++){
                    GDExtensionConstVariantPtr weight=arr_at(weights,j);if(type_of(weight)!=GDEXTENSION_VARIANT_TYPE_VECTOR2){ok=0;break;}
                    V2 influence=*(V2*)in_vec((void*)weight);if(!finite_v(influence)||influence.x<0||influence.x>=bone_count||!finite_v(displacements[j])){ok=0;break;}
                    int bone=(int)influence.x;V2 offset=rotate_vector(displacements[j],rotations[bone]);sum=add(sum,mul(add(positions[bone],offset),influence.y));
                }
            }
            for(int j=0;j<3;j++)var_drop(&values[j]);if(!ok)return;
            output[total++]=sum;
        }
    }
    for(int i=0;i<total;i++){const GDExtensionConstTypePtr args[]={&output[i]};ptrcall(node_position,targets[i],args,NULL);}
    append_number(result,1,1);
}
static void offset_indices(GDExtensionConstTypePtr input,GDExtensionTypePtr result){
    if(length(&arr,input)!=2||type_of(arr_at(input,0))!=GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY||type_of(arr_at(input,1))!=GDEXTENSION_VARIANT_TYPE_INT)return;
    GDExtensionTypePtr source=ints.inside((void*)arr_at(input,0));int64_t n=length(&ints,source),offset=*(int64_t*)in_int((void*)arr_at(input,1));
    if(n>1048576||offset<0||offset>INT32_MAX)return;
    const int32_t *indices=n?int_const(source,0):NULL;
    for(int64_t i=0;i<n;i++)if(indices[i]<0||(int64_t)indices[i]+offset>INT32_MAX)return;
    Builtin output;make_array(&ints,&output,n);int32_t *target=n?int_at(&output,0):NULL;
    for(int64_t i=0;i<n;i++)target[i]=(int32_t)(indices[i]+offset);
    append_packed(result,&ints,&output);
}
static int get_named_value(GDExtensionConstVariantPtr state,Builtin *key,Builtin *out){GDExtensionBool valid=0;named(state,key,out,&valid);return valid;}
static void compute(int64_t operation,GDExtensionConstTypePtr input,GDExtensionTypePtr result) {
    make_array(&arr,result,0);
    if(operation==1||operation==11)trail(input,result,operation==11);else if(operation==2)lattice(input,result);else if(operation==3)upload_palettes(input,result);else if(operation==4||operation==5)image_payload(input,result,operation==5);else if(operation==6)body_pose(input,result);else if(operation==7)target_rank(input,result);else if(operation==8)surface_point(input,result);else if(operation==10)soft_step(input,result);else if(operation==12)stroke_geometry(input,result);else if(operation==13)offset_indices(input,result);else if(operation==15)attachment_poses(input,result);
}
static void compute_call(void *data,GDExtensionClassInstancePtr instance,const GDExtensionConstVariantPtr *args,GDExtensionInt count,GDExtensionVariantPtr result,GDExtensionCallError *error) {
    (void)data;(void)instance;var_nil(result);error->error=GDEXTENSION_CALL_OK;
    if(count!=2||type_of(args[0])!=GDEXTENSION_VARIANT_TYPE_INT||type_of(args[1])!=GDEXTENSION_VARIANT_TYPE_ARRAY){error->error=GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT;return;}
    Builtin output;compute(*(int64_t*)in_int((void*)args[0]),arr.inside((void*)args[1]),&output);
    var_drop(result);arr.from(result,&output);arr.drop(&output);
}
static void compute_ptrcall(void *data,GDExtensionClassInstancePtr instance,const GDExtensionConstTypePtr *args,GDExtensionTypePtr result) {
    (void)data;(void)instance;compute(*(const int64_t*)args[0],args[1],result);
}
static GDExtensionObjectPtr create(void *data,GDExtensionBool post) {
    (void)data;GDExtensionObjectPtr object=construct(&parent_name);if(!object)return NULL;
    Instance *instance=alloc_mem(sizeof(*instance));if(!instance){destroy(object);return NULL;}
    instance->owner=object;set_instance(object,&class_name,instance);
    if(post){int64_t what=0;GDExtensionBool reverse=0;const GDExtensionConstTypePtr args[]={&what,&reverse};ptrcall(notification,object,args,NULL);}
    return object;
}
static void release(void *data,GDExtensionClassInstancePtr instance){(void)data;free_mem(instance);}
static void initialize(void *data,GDExtensionInitializationLevel level) {
    (void)data;if(level!=GDEXTENSION_INITIALIZATION_SCENE)return;
    name_new(&class_name,"CombatMathKernel");name_new(&parent_name,"RefCounted");
    const char *keys[]={"position","clock","head_time","points","times","cursor","count","max_distance","friendly","radius","life","phase"};
    for(int i=0;i<12;i++)name_new(&fields[i],keys[i]);
    const char *rank_keys[]={"hp","damageable","role","warp","cloaked","stun","guns","id","class","shield","maxShieldHealth","max_hp"};
    for(int i=0;i<12;i++)name_new(&rank_fields[i],rank_keys[i]);
    string_new(&friendly_string,"friendly");string_new(&shield_string,"ShieldCore");
    const char *soft_names[]={"clock","pose_clock","cue_age","hold","cue_cooldown","shock","recoil","recoil_velocity","lean","lean_velocity","flash","peak","rest","offset","velocity","constraint_margin_squared","push_strain","pull_strain","push_strain_velocity","push_bend","push_bend_velocity","push_age","push_direction","push_softness"};
    for(int i=0;i<SF_COUNT;i++)name_new(&soft_fields[i],soft_names[i]);
    const char *attachment_names[]={"node","weights","rest_displacements"};for(int i=0;i<3;i++)name_new(&attachment_fields[i],attachment_names[i]);
    GDExtensionClassCreationInfo4 creation={0};creation.is_exposed=1;creation.create_instance_func=create;creation.free_instance_func=release;
    register_class(library,&class_name,&parent_name,&creation);
    Builtin method_name,arg_names[2],empty_name,empty_string;
    name_new(&method_name,"compute");name_new(&arg_names[0],"operation");name_new(&arg_names[1],"input");name_new(&empty_name,"");string_new(&empty_string,"");
    GDExtensionPropertyInfo args[2]={0},result={0};
    for(int i=0;i<2;i++){args[i].type=i?GDEXTENSION_VARIANT_TYPE_ARRAY:GDEXTENSION_VARIANT_TYPE_INT;args[i].name=&arg_names[i];args[i].class_name=&empty_name;args[i].hint_string=&empty_string;args[i].usage=6;}
    result=args[1];result.name=&empty_name;
    GDExtensionClassMethodArgumentMetadata metadata[2]={GDEXTENSION_METHOD_ARGUMENT_METADATA_INT_IS_INT64,0};
    GDExtensionClassMethodInfo method={0};method.name=&method_name;method.call_func=compute_call;method.ptrcall_func=compute_ptrcall;
    method.method_flags=GDEXTENSION_METHOD_FLAG_NORMAL;method.has_return_value=1;method.return_value_info=&result;
    method.argument_count=2;method.arguments_info=args;method.arguments_metadata=metadata;register_method(library,&class_name,&method);
    name_drop(&method_name);for(int i=0;i<2;i++)name_drop(&arg_names[i]);name_drop(&empty_name);string_drop(&empty_string);
}
static void deinitialize(void *data,GDExtensionInitializationLevel level) {
    (void)data;if(level!=GDEXTENSION_INITIALIZATION_SCENE)return;
    unregister_class(library,&class_name);for(int i=0;i<12;i++)name_drop(&fields[i]);name_drop(&class_name);name_drop(&parent_name);
    for(int i=0;i<12;i++)name_drop(&rank_fields[i]);string_drop(&friendly_string);string_drop(&shield_string);
    for(int i=0;i<SF_COUNT;i++)name_drop(&soft_fields[i]);
    for(int i=0;i<3;i++)name_drop(&attachment_fields[i]);
}
static GDExtensionPtrBuiltInMethod builtin(GDExtensionInterfaceVariantGetPtrBuiltinMethod get,GDExtensionVariantType type,const char *key,int64_t hash) {
    Builtin name;name_new(&name,key);GDExtensionPtrBuiltInMethod result=get(type,&name,hash);name_drop(&name);return result;
}
__declspec(dllexport) GDExtensionBool combat_math_library_init(GDExtensionInterfaceGetProcAddress get,GDExtensionClassLibraryPtr owner,GDExtensionInitialization *init) {
#define LOAD(t,v,s) do { GDExtensionInterfaceFunctionPtr proc=get(s); _Static_assert(sizeof(t)==sizeof(proc),"Function pointer ABI"); memcpy(&(v),&proc,sizeof(v)); if(!(v))return 0; } while(0)
    LOAD(GDExtensionInterfaceMemAlloc,alloc_mem,"mem_alloc");LOAD(GDExtensionInterfaceMemFree,free_mem,"mem_free");
    LOAD(GDExtensionInterfaceStringNameNewWithUtf8Chars,name_new,"string_name_new_with_utf8_chars");LOAD(GDExtensionInterfaceStringNewWithUtf8Chars,string_new,"string_new_with_utf8_chars");
    LOAD(GDExtensionInterfaceVariantGetType,type_of,"variant_get_type");LOAD(GDExtensionInterfaceVariantDestroy,var_drop,"variant_destroy");LOAD(GDExtensionInterfaceVariantNewNil,var_nil,"variant_new_nil");LOAD(GDExtensionInterfaceVariantGetNamed,named,"variant_get_named");
    LOAD(GDExtensionInterfaceVariantGet,var_get,"variant_get");
    LOAD(GDExtensionInterfaceVariantSetNamed,set_named,"variant_set_named");
    LOAD(GDExtensionInterfaceArrayOperatorIndexConst,arr_at,"array_operator_index_const");
    LOAD(GDExtensionInterfacePackedVector2ArrayOperatorIndex,vec_at,"packed_vector2_array_operator_index");LOAD(GDExtensionInterfacePackedVector2ArrayOperatorIndexConst,vec_const,"packed_vector2_array_operator_index_const");
    LOAD(GDExtensionInterfacePackedColorArrayOperatorIndex,col_at,"packed_color_array_operator_index");LOAD(GDExtensionInterfacePackedFloat32ArrayOperatorIndexConst,real_const,"packed_float32_array_operator_index_const");
    LOAD(GDExtensionInterfacePackedFloat32ArrayOperatorIndex,real_at,"packed_float32_array_operator_index");
    LOAD(GDExtensionInterfacePackedInt32ArrayOperatorIndex,int_at,"packed_int32_array_operator_index");
    LOAD(GDExtensionInterfacePackedColorArrayOperatorIndexConst,col_const,"packed_color_array_operator_index_const");
    LOAD(GDExtensionInterfacePackedInt32ArrayOperatorIndexConst,int_const,"packed_int32_array_operator_index_const");
    LOAD(GDExtensionInterfacePackedByteArrayOperatorIndex,byte_at,"packed_byte_array_operator_index");
    LOAD(GDExtensionInterfacePackedFloat64ArrayOperatorIndex,double_at,"packed_float64_array_operator_index");
    LOAD(GDExtensionInterfaceVariantGetObjectInstanceId,object_id,"variant_get_object_instance_id");LOAD(GDExtensionInterfaceObjectGetInstanceFromId,object_from_id,"object_get_instance_from_id");LOAD(GDExtensionInterfaceObjectCastTo,object_cast,"object_cast_to");
    LOAD(GDExtensionInterfaceClassdbConstructObject2,construct,"classdb_construct_object2");LOAD(GDExtensionInterfaceObjectDestroy,destroy,"object_destroy");LOAD(GDExtensionInterfaceObjectSetInstance,set_instance,"object_set_instance");LOAD(GDExtensionInterfaceObjectMethodBindPtrcall,ptrcall,"object_method_bind_ptrcall");
    LOAD(GDExtensionInterfaceClassdbRegisterExtensionClass4,register_class,"classdb_register_extension_class4");LOAD(GDExtensionInterfaceClassdbRegisterExtensionClassMethod,register_method,"classdb_register_extension_class_method");LOAD(GDExtensionInterfaceClassdbUnregisterExtensionClass,unregister_class,"classdb_unregister_extension_class");
    GDExtensionInterfaceVariantGetPtrConstructor ctor;GDExtensionInterfaceVariantGetPtrDestructor dtor;GDExtensionInterfaceVariantGetPtrBuiltinMethod get_builtin;
    GDExtensionInterfaceGetVariantFromTypeConstructor from;GDExtensionInterfaceGetVariantGetInternalPtrFunc inside;GDExtensionInterfaceClassdbGetMethodBind get_method;
    GDExtensionInterfaceGlobalGetSingleton get_singleton;GDExtensionInterfaceClassdbGetClassTag get_tag;
    GDExtensionInterfaceVariantGetPtrOperatorEvaluator get_operator;
    GDExtensionInterfaceVariantGetPtrUtilityFunction get_utility;
    LOAD(GDExtensionInterfaceVariantGetPtrConstructor,ctor,"variant_get_ptr_constructor");LOAD(GDExtensionInterfaceVariantGetPtrDestructor,dtor,"variant_get_ptr_destructor");LOAD(GDExtensionInterfaceVariantGetPtrBuiltinMethod,get_builtin,"variant_get_ptr_builtin_method");
    LOAD(GDExtensionInterfaceGetVariantFromTypeConstructor,from,"get_variant_from_type_constructor");LOAD(GDExtensionInterfaceGetVariantGetInternalPtrFunc,inside,"variant_get_ptr_internal_getter");LOAD(GDExtensionInterfaceClassdbGetMethodBind,get_method,"classdb_get_method_bind");
    LOAD(GDExtensionInterfaceGlobalGetSingleton,get_singleton,"global_get_singleton");LOAD(GDExtensionInterfaceClassdbGetClassTag,get_tag,"classdb_get_class_tag");
    LOAD(GDExtensionInterfaceVariantGetPtrOperatorEvaluator,get_operator,"variant_get_ptr_operator_evaluator");
    LOAD(GDExtensionInterfaceVariantGetPtrUtilityFunction,get_utility,"variant_get_ptr_utility_function");
#undef LOAD
    name_drop=dtor(GDEXTENSION_VARIANT_TYPE_STRING_NAME);string_drop=dtor(GDEXTENSION_VARIANT_TYPE_STRING);
    Builtin exp_name;name_new(&exp_name,"exp");engine_exp=get_utility(&exp_name,2140049587LL);name_drop(&exp_name);if(!engine_exp)return 0;
    dictionary_erase=builtin(get_builtin,GDEXTENSION_VARIANT_TYPE_DICTIONARY,"erase",1776646889LL);in_dictionary=inside(GDEXTENSION_VARIANT_TYPE_DICTIONARY);from_name=from(GDEXTENSION_VARIANT_TYPE_STRING_NAME);
    if(!dictionary_erase||!in_dictionary||!from_name)return 0;
    Type *types[]={&arr,&vecs,&cols,&reals,&ints,&bytes,&doubles};GDExtensionVariantType ids[]={GDEXTENSION_VARIANT_TYPE_ARRAY,GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR2_ARRAY,GDEXTENSION_VARIANT_TYPE_PACKED_COLOR_ARRAY,GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY,GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY,GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY,GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT64_ARRAY};
    for(int i=0;i<7;i++){
        types[i]->make=ctor(ids[i],0);types[i]->drop=dtor(ids[i]);types[i]->size=builtin(get_builtin,ids[i],"size",3173160232LL);
        types[i]->resize=builtin(get_builtin,ids[i],"resize",848867239LL);types[i]->from=from(ids[i]);types[i]->inside=inside(ids[i]);
        if(!types[i]->make||!types[i]->drop||!types[i]->size||!types[i]->resize||!types[i]->from||!types[i]->inside)return 0;
    }
    arr_append=builtin(get_builtin,GDEXTENSION_VARIANT_TYPE_ARRAY,"append",3316032543LL);
    from_int=from(GDEXTENSION_VARIANT_TYPE_INT);from_float=from(GDEXTENSION_VARIANT_TYPE_FLOAT);
    from_vec=from(GDEXTENSION_VARIANT_TYPE_VECTOR2);
    in_int=inside(GDEXTENSION_VARIANT_TYPE_INT);in_float=inside(GDEXTENSION_VARIANT_TYPE_FLOAT);in_bool=inside(GDEXTENSION_VARIANT_TYPE_BOOL);in_vec=inside(GDEXTENSION_VARIANT_TYPE_VECTOR2);
    in_transform=inside(GDEXTENSION_VARIANT_TYPE_TRANSFORM2D);in_rid=inside(GDEXTENSION_VARIANT_TYPE_RID);
    in_color=inside(GDEXTENSION_VARIANT_TYPE_COLOR);
    in_string=inside(GDEXTENSION_VARIANT_TYPE_STRING);string_equal=get_operator(GDEXTENSION_VARIANT_OP_EQUAL,GDEXTENSION_VARIANT_TYPE_STRING,GDEXTENSION_VARIANT_TYPE_STRING);
    vector_rotated=builtin(get_builtin,GDEXTENSION_VARIANT_TYPE_VECTOR2,"rotated",2544004089LL);
    Builtin obj,note;name_new(&obj,"Object");name_new(&note,"notification");notification=get_method(&obj,&note,4023243586LL);name_drop(&obj);name_drop(&note);
    Builtin canvas_name,transform_name,server_name,bone_name,base_name,attach_name,node_name;
    name_new(&canvas_name,"CanvasItem");name_new(&transform_name,"get_transform");node_transform=get_method(&canvas_name,&transform_name,3814499831LL);
    name_new(&server_name,"RenderingServer");rendering_server=get_singleton(&server_name);
    name_new(&bone_name,"skeleton_bone_set_transform_2d");rs_bone=get_method(&server_name,&bone_name,736082694LL);
    name_new(&base_name,"skeleton_set_base_transform_2d");rs_base=get_method(&server_name,&base_name,1246044741LL);
    name_new(&attach_name,"canvas_item_attach_skeleton");rs_attach=get_method(&server_name,&attach_name,395945892LL);
    name_new(&node_name,"Node2D");node2d_tag=get_tag(&node_name);
    Builtin position_name,rotation_name;name_new(&position_name,"set_position");name_new(&rotation_name,"set_rotation");
    node_position=get_method(&node_name,&position_name,743155724LL);node_rotation=get_method(&node_name,&rotation_name,373806689LL);name_drop(&position_name);name_drop(&rotation_name);
    name_new(&position_name,"get_position");name_new(&rotation_name,"get_rotation");node_get_position=get_method(&node_name,&position_name,3341600327LL);node_get_rotation=get_method(&node_name,&rotation_name,1740695150LL);name_drop(&position_name);name_drop(&rotation_name);
    name_drop(&canvas_name);name_drop(&transform_name);name_drop(&server_name);name_drop(&bone_name);name_drop(&base_name);name_drop(&attach_name);name_drop(&node_name);
    Builtin image_name,get_data_name,set_data_name,width_name,height_name,format_name;
    name_new(&image_name,"Image");image_tag=get_tag(&image_name);
    name_new(&get_data_name,"get_data");image_data=get_method(&image_name,&get_data_name,2362200018LL);
    name_new(&set_data_name,"set_data");image_set=get_method(&image_name,&set_data_name,2740482212LL);
    name_new(&width_name,"get_width");image_width=get_method(&image_name,&width_name,3905245786LL);
    name_new(&height_name,"get_height");image_height=get_method(&image_name,&height_name,3905245786LL);
    name_new(&format_name,"get_format");image_format=get_method(&image_name,&format_name,3847873762LL);
    name_drop(&image_name);name_drop(&get_data_name);name_drop(&set_data_name);name_drop(&width_name);name_drop(&height_name);name_drop(&format_name);
    Builtin geometry_name,inside_name,closest_name;name_new(&geometry_name,"Geometry2D");geometry_server=get_singleton(&geometry_name);
    name_new(&inside_name,"is_point_in_polygon");geometry_inside=get_method(&geometry_name,&inside_name,738277916LL);
    name_new(&closest_name,"get_closest_point_to_segment");geometry_closest=get_method(&geometry_name,&closest_name,4172901909LL);
    name_drop(&geometry_name);name_drop(&inside_name);name_drop(&closest_name);
    if(!arr_append||!from_int||!from_float||!in_int||!in_float||!in_bool||!in_vec||!notification)return 0;
    if(!in_transform||!in_rid||!node_transform||!rendering_server||!rs_bone||!rs_base||!rs_attach||!node2d_tag)return 0;
    if(!node_position||!node_rotation||!node_get_position||!node_get_rotation)return 0;
    if(!in_color||!vector_rotated||!image_tag||!image_data||!image_set||!image_width||!image_height||!image_format||!byte_at)return 0;
    if(!in_string||!string_equal||!var_get)return 0;
    if(!geometry_server||!geometry_inside||!geometry_closest||!from_vec)return 0;
    library=owner;init->minimum_initialization_level=GDEXTENSION_INITIALIZATION_SCENE;init->userdata=NULL;init->initialize=initialize;init->deinitialize=deinitialize;return 1;
}
