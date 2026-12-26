.class public final Lcom/oplus/ocs/camera/compat/Cam6Macro;
.super Ljava/lang/Object;
.source "Cam6Macro.java"


# static fields
.field private static volatile sActive:Z

.field private static volatile sApplies:Z

.field private static sLast:J

.field private static sMaxW:I

.field private static sMiss:I

.field private static sModeKey:Landroid/hardware/camera2/CaptureRequest$Key;

.field private static sOff:I

.field private static sOn:I

.field private static sScaleKey:Landroid/hardware/camera2/CaptureRequest$Key;

.field private static sSugKey:Landroid/hardware/camera2/CaptureResult$Key;

.field private static volatile sZoomOk:Z


# direct methods
.method static constructor <clinit>()V
    .registers 3

    new-instance v0, Landroid/hardware/camera2/CaptureRequest$Key;

    const-string v1, "com.oneplus.camera2.metadata.IsMacroMode"

    const-class v2, Ljava/lang/Integer;

    invoke-direct {v0, v1, v2}, Landroid/hardware/camera2/CaptureRequest$Key;-><init>(Ljava/lang/String;Ljava/lang/Class;)V

    sput-object v0, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sModeKey:Landroid/hardware/camera2/CaptureRequest$Key;

    new-instance v0, Landroid/hardware/camera2/CaptureResult$Key;

    const-string v1, "com.oneplus.camera2.metadata.IsMacroSuggested"

    invoke-direct {v0, v1, v2}, Landroid/hardware/camera2/CaptureResult$Key;-><init>(Ljava/lang/String;Ljava/lang/Class;)V

    sput-object v0, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sSugKey:Landroid/hardware/camera2/CaptureResult$Key;

    new-instance v0, Landroid/hardware/camera2/CaptureRequest$Key;

    const-string v1, "com.oneplus.camera2.metadata.fScale"

    const-class v2, Ljava/lang/Float;

    invoke-direct {v0, v1, v2}, Landroid/hardware/camera2/CaptureRequest$Key;-><init>(Ljava/lang/String;Ljava/lang/Class;)V

    sput-object v0, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sScaleKey:Landroid/hardware/camera2/CaptureRequest$Key;

    const/4 v0, 0x1

    sput-boolean v0, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sZoomOk:Z

    return-void
.end method

.method public constructor <init>()V
    .registers 1

    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    return-void
.end method

.method public static apply(Ljava/lang/Object;)V
    .registers 6

    :try_start_0
    sget-boolean v0, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sApplies:Z

    if-eqz v0, :cond_51

    if-eqz p0, :cond_51

    check-cast p0, Landroid/hardware/camera2/CaptureRequest$Builder;

    sget-object v0, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sScaleKey:Landroid/hardware/camera2/CaptureRequest$Key;

    invoke-virtual {p0, v0}, Landroid/hardware/camera2/CaptureRequest$Builder;->get(Landroid/hardware/camera2/CaptureRequest$Key;)Ljava/lang/Object;

    move-result-object v0

    check-cast v0, Ljava/lang/Float;

    if-eqz v0, :cond_51

    invoke-virtual {v0}, Ljava/lang/Float;->floatValue()F

    move-result v0

    const v1, 0x3f733333    # 0.95f

    cmpg-float v1, v0, v1

    if-ltz v1, :cond_28

    const v1, 0x3f866666    # 1.05f

    cmpl-float v1, v0, v1

    if-gtz v1, :cond_28

    const/4 v0, 0x1

    sput-boolean v0, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sZoomOk:Z

    goto :goto_3e

    :cond_28
    const/4 v0, 0x0

    sput-boolean v0, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sZoomOk:Z

    sget-boolean v1, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sActive:Z

    if-eqz v1, :cond_3e

    sput-boolean v0, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sActive:Z

    sput v0, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sOn:I

    invoke-static {}, Landroid/os/SystemClock;->uptimeMillis()J

    move-result-wide v1

    sput-wide v1, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sLast:J

    const-string v0, "macro OFF (zoom left 1x)"

    invoke-static {v0}, Lcom/oplus/ocs/camera/compat/Cam6Macro;->log(Ljava/lang/String;)V

    :cond_3e
    :goto_3e
    const/4 v0, 0x0

    sget-boolean v1, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sActive:Z

    if-eqz v1, :cond_48

    sget-boolean v1, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sZoomOk:Z

    if-eqz v1, :cond_48

    const/4 v0, 0x1

    :cond_48
    invoke-static {v0}, Ljava/lang/Integer;->valueOf(I)Ljava/lang/Integer;

    move-result-object v0

    sget-object v1, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sModeKey:Landroid/hardware/camera2/CaptureRequest$Key;

    invoke-virtual {p0, v1, v0}, Landroid/hardware/camera2/CaptureRequest$Builder;->set(Landroid/hardware/camera2/CaptureRequest$Key;Ljava/lang/Object;)V
    :try_end_51
    .catch Ljava/lang/Throwable; {:try_start_0 .. :try_end_51} :catch_52

    :cond_51
    return-void

    :catch_52
    move-exception v0

    return-void
.end method

.method private static log(Ljava/lang/String;)V
    .registers 2

    const-string v0, "Cam6Macro"

    return-void
.end method

.method private static miss()V
    .registers 3

    sget v0, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sMiss:I

    add-int/lit8 v0, v0, 0x1

    sput v0, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sMiss:I

    const/16 v1, 0x1e

    if-lt v0, v1, :cond_21

    sget-boolean v1, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sApplies:Z

    if-eqz v1, :cond_21

    const/4 v0, 0x0

    sput-boolean v0, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sApplies:Z

    sput-boolean v0, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sActive:Z

    sput v0, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sOn:I

    sput v0, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sOff:I

    sput v0, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sMaxW:I

    const/4 v0, 0x1

    sput-boolean v0, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sZoomOk:Z

    const-string v0, "feature off (no IsMacroSuggested in photo results)"

    invoke-static {v0}, Lcom/oplus/ocs/camera/compat/Cam6Macro;->log(Ljava/lang/String;)V

    :cond_21
    return-void
.end method

.method public static onResult(Ljava/lang/Object;Ljava/lang/Object;)V
    .registers 11

    :try_start_0
    if-eqz p0, :cond_7a

    if-eqz p1, :cond_7a

    check-cast p0, Lcom/oplus/ocs/camera/common/util/ApsRequestTag;

    iget-object v0, p0, Lcom/oplus/ocs/camera/common/util/ApsRequestTag;->mModeName:Ljava/lang/String;

    const-string v1, "photo_mode"

    invoke-virtual {v1, v0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v0

    if-eqz v0, :cond_7a

    check-cast p1, Landroid/hardware/camera2/CaptureResult;

    sget-object v0, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sSugKey:Landroid/hardware/camera2/CaptureResult$Key;

    invoke-virtual {p1, v0}, Landroid/hardware/camera2/CaptureResult;->get(Landroid/hardware/camera2/CaptureResult$Key;)Ljava/lang/Object;

    move-result-object v0

    check-cast v0, Ljava/lang/Integer;

    if-eqz v0, :cond_7a

    const/4 v1, 0x0

    sput v1, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sMiss:I

    sget-boolean v1, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sApplies:Z

    if-nez v1, :cond_2b

    const/4 v1, 0x1

    sput-boolean v1, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sApplies:Z

    const-string v1, "feature on (rear photo results carry IsMacroSuggested)"

    invoke-static {v1}, Lcom/oplus/ocs/camera/compat/Cam6Macro;->log(Ljava/lang/String;)V

    :cond_2b
    invoke-virtual {v0}, Ljava/lang/Integer;->intValue()I

    move-result v0

    sget-boolean v1, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sActive:Z

    sget-boolean v2, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sZoomOk:Z

    invoke-static {}, Landroid/os/SystemClock;->uptimeMillis()J

    move-result-wide v3

    sget-wide v5, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sLast:J

    sub-long v5, v3, v5

    const-wide/16 v7, 0x3e8

    cmp-long v5, v5, v7

    if-eqz v0, :cond_5e

    if-eqz v2, :cond_5e

    const/4 v0, 0x0

    sput v0, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sOff:I

    sget v0, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sOn:I

    add-int/lit8 v0, v0, 0x1

    sput v0, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sOn:I

    if-nez v1, :cond_7d

    const/4 v2, 0x4

    if-lt v0, v2, :cond_7d

    if-ltz v5, :cond_7d

    const/4 v0, 0x1

    sput-boolean v0, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sActive:Z

    sput-wide v3, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sLast:J

    const-string v0, "macro ON (HAL IsMacroSuggested)"

    invoke-static {v0}, Lcom/oplus/ocs/camera/compat/Cam6Macro;->log(Ljava/lang/String;)V

    goto :goto_7d

    :cond_5e
    const/4 v0, 0x0

    sput v0, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sOn:I

    sget v0, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sOff:I

    add-int/lit8 v0, v0, 0x1

    sput v0, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sOff:I

    if-eqz v1, :cond_7d

    const/16 v2, 0xa

    if-lt v0, v2, :cond_7d

    if-ltz v5, :cond_7d

    const/4 v0, 0x0

    sput-boolean v0, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sActive:Z

    sput-wide v3, Lcom/oplus/ocs/camera/compat/Cam6Macro;->sLast:J

    const-string v0, "macro OFF (not suggested)"

    invoke-static {v0}, Lcom/oplus/ocs/camera/compat/Cam6Macro;->log(Ljava/lang/String;)V

    goto :goto_7d

    :cond_7a
    invoke-static {}, Lcom/oplus/ocs/camera/compat/Cam6Macro;->miss()V
    :try_end_7d
    .catch Ljava/lang/Throwable; {:try_start_0 .. :try_end_7d} :catch_7e

    :cond_7d
    :goto_7d
    return-void

    :catch_7e
    move-exception v0

    return-void
.end method
