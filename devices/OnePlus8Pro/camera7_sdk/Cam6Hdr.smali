.class public final Lcom/oplus/ocs/camera/compat/Cam6Hdr;
.super Ljava/lang/Object;
.source "Cam6Hdr.java"


# static fields
.field private static volatile sBeautyLogged:Z

.field private static volatile sForced:Z

.field private static sKeyBeauty:Landroid/hardware/camera2/CaptureRequest$Key;

.field private static sKeyDet:Landroid/hardware/camera2/CaptureResult$Key;

.field private static sKeyOut:Landroid/hardware/camera2/CaptureResult$Key;

.field private static volatile sLast:I

.field private static sResults:Ljava/lang/reflect/Field;

.field private static volatile sSensorLogged:Z

.field private static sSet:Ljava/lang/reflect/Method;


# direct methods
.method static constructor <clinit>()V
    .registers 1

    const/4 v0, -0x1

    sput v0, Lcom/oplus/ocs/camera/compat/Cam6Hdr;->sLast:I

    return-void
.end method

.method public constructor <init>()V
    .registers 1

    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    return-void
.end method

.method public static force(Ljava/lang/Object;)V
    .registers 10

    :try_start_0
    instance-of v0, p0, Lcom/oplus/ocs/camera/consumer/apsAdapter/adapter/ApsAdapterDecision$DecisionResult;

    if-eqz v0, :cond_be

    check-cast p0, Lcom/oplus/ocs/camera/consumer/apsAdapter/adapter/ApsAdapterDecision$DecisionResult;

    iget v0, p0, Lcom/oplus/ocs/camera/consumer/apsAdapter/adapter/ApsAdapterDecision$DecisionResult;->mCameraId:I

    const/4 v1, 0x1

    if-ne v0, v1, :cond_b3

    const/4 v2, 0x2

    iget v0, p0, Lcom/oplus/ocs/camera/consumer/apsAdapter/adapter/ApsAdapterDecision$DecisionResult;->mApsDecisionFeatureType:I

    const/16 v3, 0x1e

    if-eq v0, v3, :cond_18

    if-ne v0, v2, :cond_b3

    sget v0, Lcom/oplus/ocs/camera/compat/Cam6Hdr;->sLast:I

    if-ne v0, v1, :cond_b3

    :cond_18
    const/4 v0, 0x4

    iput v0, p0, Lcom/oplus/ocs/camera/consumer/apsAdapter/adapter/ApsAdapterDecision$DecisionResult;->mApsDecisionFeatureType:I

    const/16 v0, 0xb

    iput v0, p0, Lcom/oplus/ocs/camera/consumer/apsAdapter/adapter/ApsAdapterDecision$DecisionResult;->mApsDecisionSceneMode:I

    iput v2, p0, Lcom/oplus/ocs/camera/consumer/apsAdapter/adapter/ApsAdapterDecision$DecisionResult;->mApsBracketMode:I

    const/4 v0, 0x3

    iput v0, p0, Lcom/oplus/ocs/camera/consumer/apsAdapter/adapter/ApsAdapterDecision$DecisionResult;->mMultiFrameCount:I

    const/16 v0, 0x14

    new-array v0, v0, [I

    const/4 v3, -0x6

    aput v3, v0, v1

    const/16 v4, -0x17

    aput v4, v0, v2

    iput-object v0, p0, Lcom/oplus/ocs/camera/consumer/apsAdapter/adapter/ApsAdapterDecision$DecisionResult;->mCaptureEVList:[I

    iget-object v0, p0, Lcom/oplus/ocs/camera/consumer/apsAdapter/adapter/ApsAdapterDecision$DecisionResult;->mApsAlgoFlag:[Ljava/lang/String;

    const-string v5, "aps_algo_hdr"

    if-nez v0, :cond_3d

    new-array v0, v1, [Ljava/lang/String;

    const/4 v3, 0x0

    aput-object v5, v0, v3

    goto :goto_68

    :cond_3d
    array-length v3, v0

    const/4 v4, 0x0

    :goto_3f
    if-ge v4, v3, :cond_5d

    aget-object v6, v0, v4

    const-string v7, "aps_algo_none"

    invoke-virtual {v7, v6}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v7

    if-nez v7, :cond_54

    invoke-virtual {v5, v6}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v7

    if-nez v7, :cond_68

    add-int/lit8 v4, v4, 0x1

    goto :goto_3f

    :cond_54
    invoke-virtual {v0}, [Ljava/lang/String;->clone()Ljava/lang/Object;

    move-result-object v0

    check-cast v0, [Ljava/lang/String;

    aput-object v5, v0, v4

    goto :goto_68

    :cond_5d
    add-int/lit8 v4, v3, 0x1

    new-array v6, v4, [Ljava/lang/String;

    const/4 v4, 0x0

    aput-object v5, v6, v4

    invoke-static {v0, v4, v6, v1, v3}, Ljava/lang/System;->arraycopy(Ljava/lang/Object;ILjava/lang/Object;II)V

    move-object v0, v6

    :cond_68
    :goto_68
    array-length v3, v0

    const/4 v4, 0x0

    const/4 v6, 0x0

    :goto_6b
    if-ge v4, v3, :cond_7c

    aget-object v7, v0, v4

    const-string v8, "aps_algo_face_rectify"

    invoke-virtual {v8, v7}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v7

    if-nez v7, :cond_79

    add-int/lit8 v6, v6, 0x1

    :cond_79
    add-int/lit8 v4, v4, 0x1

    goto :goto_6b

    :cond_7c
    if-eq v6, v3, :cond_96

    new-array v7, v6, [Ljava/lang/String;

    const/4 v4, 0x0

    const/4 v6, 0x0

    :goto_82
    if-ge v4, v3, :cond_95

    aget-object v8, v0, v4

    const-string v5, "aps_algo_face_rectify"

    invoke-virtual {v5, v8}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v5

    if-nez v5, :cond_92

    aput-object v8, v7, v6

    add-int/lit8 v6, v6, 0x1

    :cond_92
    add-int/lit8 v4, v4, 0x1

    goto :goto_82

    :cond_95
    move-object v0, v7

    :cond_96
    iput-object v0, p0, Lcom/oplus/ocs/camera/consumer/apsAdapter/adapter/ApsAdapterDecision$DecisionResult;->mApsAlgoFlag:[Ljava/lang/String;

    sget-boolean v2, Lcom/oplus/ocs/camera/compat/Cam6Hdr;->sForced:Z

    if-nez v2, :cond_be

    sput-boolean v1, Lcom/oplus/ocs/camera/compat/Cam6Hdr;->sForced:Z

    new-instance v2, Ljava/lang/StringBuilder;

    const-string v3, "front decision forced to HDR (feature 4, 3 frames EV 0,-6,-23) algo="

    invoke-direct {v2, v3}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    invoke-static {v0}, Ljava/util/Arrays;->toString([Ljava/lang/Object;)Ljava/lang/String;

    move-result-object v3

    invoke-virtual {v2, v3}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    invoke-virtual {v2}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v2

    const-string v3, "Cam6Hdr"

    goto :goto_be

    :cond_b3
    sget-boolean v2, Lcom/oplus/ocs/camera/compat/Cam6Hdr;->sForced:Z

    if-eqz v2, :cond_be

    const/4 v2, 0x0

    sput-boolean v2, Lcom/oplus/ocs/camera/compat/Cam6Hdr;->sForced:Z

    const-string v2, "Cam6Hdr"

    const-string v3, "front decision back to V6 choice"
    :try_end_be
    .catch Ljava/lang/Throwable; {:try_start_0 .. :try_end_be} :catch_bf

    :cond_be
    :goto_be
    return-void

    :catch_bf
    move-exception v0

    return-void
.end method

.method public static inject(Ljava/lang/Object;Ljava/lang/Object;)V
    .registers 12

    :try_start_0
    if-eqz p0, :cond_d0

    if-eqz p1, :cond_d0

    check-cast p0, Landroid/hardware/camera2/CaptureRequest;

    invoke-virtual {p0}, Landroid/hardware/camera2/CaptureRequest;->getTag()Ljava/lang/Object;

    move-result-object v0

    instance-of v1, v0, Lcom/oplus/ocs/camera/common/util/CameraRequestTag;

    if-eqz v1, :cond_d0

    check-cast v0, Lcom/oplus/ocs/camera/common/util/CameraRequestTag;

    iget-object v0, v0, Lcom/oplus/ocs/camera/common/util/CameraRequestTag;->mCameraType:Ljava/lang/String;

    if-eqz v0, :cond_d0

    const-string v1, "front"

    invoke-virtual {v0, v1}, Ljava/lang/String;->startsWith(Ljava/lang/String;)Z

    move-result v1

    if-eqz v1, :cond_d0

    check-cast p1, Lcom/oplus/hardware/camera2/OplusCaptureResult;

    invoke-interface {p1}, Lcom/oplus/hardware/camera2/OplusCaptureResult;->getCaptureResult()Landroid/hardware/camera2/CaptureResult;

    move-result-object v2

    if-eqz v2, :cond_d0

    sget-object v3, Lcom/oplus/ocs/camera/compat/Cam6Hdr;->sKeyDet:Landroid/hardware/camera2/CaptureResult$Key;

    if-nez v3, :cond_4c

    new-instance v3, Landroid/hardware/camera2/CaptureResult$Key;

    const-string v4, "com.qti.stats_control.hdr_detected"

    const-class v5, Ljava/lang/Integer;

    invoke-direct {v3, v4, v5}, Landroid/hardware/camera2/CaptureResult$Key;-><init>(Ljava/lang/String;Ljava/lang/Class;)V

    new-instance v4, Landroid/hardware/camera2/CaptureResult$Key;

    const-string v5, "com.oplus.omoji.init"

    const-class v6, [B

    invoke-direct {v4, v5, v6}, Landroid/hardware/camera2/CaptureResult$Key;-><init>(Ljava/lang/String;Ljava/lang/Class;)V

    sput-object v4, Lcom/oplus/ocs/camera/compat/Cam6Hdr;->sKeyOut:Landroid/hardware/camera2/CaptureResult$Key;

    const-class v4, Landroid/hardware/camera2/CaptureResult;

    const-string v5, "mResults"

    invoke-virtual {v4, v5}, Ljava/lang/Class;->getDeclaredField(Ljava/lang/String;)Ljava/lang/reflect/Field;

    move-result-object v4

    const/4 v5, 0x1

    invoke-virtual {v4, v5}, Ljava/lang/reflect/Field;->setAccessible(Z)V

    sput-object v4, Lcom/oplus/ocs/camera/compat/Cam6Hdr;->sResults:Ljava/lang/reflect/Field;

    sput-object v3, Lcom/oplus/ocs/camera/compat/Cam6Hdr;->sKeyDet:Landroid/hardware/camera2/CaptureResult$Key;

    :cond_4c
    const/4 v4, 0x0

    invoke-virtual {v2, v3}, Landroid/hardware/camera2/CaptureResult;->get(Landroid/hardware/camera2/CaptureResult$Key;)Ljava/lang/Object;

    move-result-object v5

    if-eqz v5, :cond_59

    check-cast v5, Ljava/lang/Integer;

    invoke-virtual {v5}, Ljava/lang/Integer;->intValue()I

    move-result v4

    :cond_59
    if-lez v4, :cond_5f

    const/4 v4, 0x1

    const/16 v6, 0x3c

    goto :goto_61

    :cond_5f
    const/4 v4, 0x0

    const/4 v6, 0x0

    :goto_61
    new-instance v5, Ljava/lang/StringBuilder;

    const-string v7, "ASD_hdr_scene;int;"

    invoke-direct {v5, v7}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    invoke-virtual {v5, v4}, Ljava/lang/StringBuilder;->append(I)Ljava/lang/StringBuilder;

    const-string v7, ";ASD_hdr_scope;int;"

    invoke-virtual {v5, v7}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    invoke-virtual {v5, v6}, Ljava/lang/StringBuilder;->append(I)Ljava/lang/StringBuilder;

    const-string v7, ";"

    invoke-virtual {v5, v7}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    invoke-virtual {v5}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v5

    invoke-virtual {v5}, Ljava/lang/String;->getBytes()[B

    move-result-object v7

    array-length v8, v7

    add-int/lit8 v8, v8, 0x1

    invoke-static {v7, v8}, Ljava/util/Arrays;->copyOf([BI)[B

    move-result-object v7

    sget-object v8, Lcom/oplus/ocs/camera/compat/Cam6Hdr;->sResults:Ljava/lang/reflect/Field;

    invoke-virtual {v8, v2}, Ljava/lang/reflect/Field;->get(Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object v8

    if-eqz v8, :cond_d0

    sget-object v9, Lcom/oplus/ocs/camera/compat/Cam6Hdr;->sSet:Ljava/lang/reflect/Method;

    if-nez v9, :cond_ac

    invoke-virtual {v8}, Ljava/lang/Object;->getClass()Ljava/lang/Class;

    move-result-object v9

    const/4 v1, 0x2

    new-array v1, v1, [Ljava/lang/Class;

    const-class p0, Landroid/hardware/camera2/CaptureResult$Key;

    const/4 v0, 0x0

    aput-object p0, v1, v0

    const-class p0, Ljava/lang/Object;

    const/4 v0, 0x1

    aput-object p0, v1, v0

    const-string p0, "set"

    invoke-virtual {v9, p0, v1}, Ljava/lang/Class;->getMethod(Ljava/lang/String;[Ljava/lang/Class;)Ljava/lang/reflect/Method;

    move-result-object v9

    sput-object v9, Lcom/oplus/ocs/camera/compat/Cam6Hdr;->sSet:Ljava/lang/reflect/Method;

    :cond_ac
    const/4 v1, 0x2

    new-array v1, v1, [Ljava/lang/Object;

    sget-object p0, Lcom/oplus/ocs/camera/compat/Cam6Hdr;->sKeyOut:Landroid/hardware/camera2/CaptureResult$Key;

    const/4 v0, 0x0

    aput-object p0, v1, v0

    const/4 v0, 0x1

    aput-object v7, v1, v0

    invoke-virtual {v9, v8, v1}, Ljava/lang/reflect/Method;->invoke(Ljava/lang/Object;[Ljava/lang/Object;)Ljava/lang/Object;

    sget v0, Lcom/oplus/ocs/camera/compat/Cam6Hdr;->sLast:I

    if-eq v0, v4, :cond_d0

    sput v4, Lcom/oplus/ocs/camera/compat/Cam6Hdr;->sLast:I

    new-instance v0, Ljava/lang/StringBuilder;

    const-string v1, "front aps.result.data = "

    invoke-direct {v0, v1}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    invoke-virtual {v0, v5}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    invoke-virtual {v0}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v0

    const-string v1, "Cam6Hdr"
    :try_end_d0
    .catch Ljava/lang/Throwable; {:try_start_0 .. :try_end_d0} :catch_d1

    :cond_d0
    return-void

    :catch_d1
    move-exception v0

    sget v1, Lcom/oplus/ocs/camera/compat/Cam6Hdr;->sLast:I

    const/4 v2, -0x2

    if-eq v1, v2, :cond_e9

    sput v2, Lcom/oplus/ocs/camera/compat/Cam6Hdr;->sLast:I

    new-instance v1, Ljava/lang/StringBuilder;

    const-string v2, "inject failed: "

    invoke-direct {v1, v2}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    invoke-virtual {v1, v0}, Ljava/lang/StringBuilder;->append(Ljava/lang/Object;)Ljava/lang/StringBuilder;

    invoke-virtual {v1}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v1

    const-string v2, "Cam6Hdr"

    :cond_e9
    return-void
.end method

.method public static injectSensor(Ljava/lang/Object;Ljava/lang/Object;)V
    .registers 9

    :try_start_0
    if-eqz p0, :cond_7d

    instance-of v0, p1, Lcom/oplus/ocs/camera/common/util/CameraRequestTag;

    if-eqz v0, :cond_7d

    check-cast p1, Lcom/oplus/ocs/camera/common/util/CameraRequestTag;

    iget-object v0, p1, Lcom/oplus/ocs/camera/common/util/CameraRequestTag;->mCameraType:Ljava/lang/String;

    if-eqz v0, :cond_7d

    const-string v1, "front"

    invoke-virtual {v0, v1}, Ljava/lang/String;->startsWith(Ljava/lang/String;)Z

    move-result v1

    if-eqz v1, :cond_7d

    iget v0, p1, Lcom/oplus/ocs/camera/common/util/CameraRequestTag;->mApsDecisionFeatureType:I

    const/4 v1, 0x4

    if-ne v0, v1, :cond_7d

    iget-object v0, p1, Lcom/oplus/ocs/camera/common/util/CameraRequestTag;->mApsAlgoFlags:[Ljava/lang/String;

    if-eqz v0, :cond_2e

    array-length v1, v0

    const/4 v2, 0x0

    :goto_1f
    if-ge v2, v1, :cond_2e

    aget-object v3, v0, v2

    const-string v4, "aps_algo_face_rectify"

    invoke-virtual {v4, v3}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v3

    if-nez v3, :cond_7d

    add-int/lit8 v2, v2, 0x1

    goto :goto_1f

    :cond_2e
    const-class v1, Landroid/hardware/camera2/CaptureResult;

    const-string v2, "mResults"

    invoke-virtual {v1, v2}, Ljava/lang/Class;->getDeclaredField(Ljava/lang/String;)Ljava/lang/reflect/Field;

    move-result-object v1

    const/4 v2, 0x1

    invoke-virtual {v1, v2}, Ljava/lang/reflect/Field;->setAccessible(Z)V

    invoke-virtual {v1, p0}, Ljava/lang/reflect/Field;->get(Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object v1

    if-eqz v1, :cond_7d

    invoke-virtual {v1}, Ljava/lang/Object;->getClass()Ljava/lang/Class;

    move-result-object v2

    const/4 v3, 0x2

    new-array v3, v3, [Ljava/lang/Class;

    const-class v4, Landroid/hardware/camera2/CaptureResult$Key;

    const/4 v5, 0x0

    aput-object v4, v3, v5

    const-class v4, Ljava/lang/Object;

    const/4 v5, 0x1

    aput-object v4, v3, v5

    const-string v4, "set"

    invoke-virtual {v2, v4, v3}, Ljava/lang/Class;->getMethod(Ljava/lang/String;[Ljava/lang/Class;)Ljava/lang/reflect/Method;

    move-result-object v2

    new-instance v3, Landroid/hardware/camera2/CaptureResult$Key;

    const-string v4, "com.oneplus.node.omoji.CurrentMode"

    const-class v5, [B

    invoke-direct {v3, v4, v5}, Landroid/hardware/camera2/CaptureResult$Key;-><init>(Ljava/lang/String;Ljava/lang/Class;)V

    const/4 v4, 0x7

    new-array v4, v4, [B

    fill-array-data v4, :array_90

    const/4 v5, 0x2

    new-array v5, v5, [Ljava/lang/Object;

    const/4 v6, 0x0

    aput-object v3, v5, v6

    const/4 v6, 0x1

    aput-object v4, v5, v6

    invoke-virtual {v2, v1, v5}, Ljava/lang/reflect/Method;->invoke(Ljava/lang/Object;[Ljava/lang/Object;)Ljava/lang/Object;

    sget-boolean v0, Lcom/oplus/ocs/camera/compat/Cam6Hdr;->sSensorLogged:Z

    if-nez v0, :cond_7d

    const/4 v0, 0x1

    sput-boolean v0, Lcom/oplus/ocs/camera/compat/Cam6Hdr;->sSensorLogged:Z

    const-string v0, "Cam6Hdr"

    const-string v1, "front capture SensorName = imx471 injected"
    :try_end_7d
    .catch Ljava/lang/Throwable; {:try_start_0 .. :try_end_7d} :catch_7e

    :cond_7d
    return-void

    :catch_7e
    move-exception v0

    new-instance v1, Ljava/lang/StringBuilder;

    const-string v2, "sensor name inject failed: "

    invoke-direct {v1, v2}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    invoke-virtual {v1, v0}, Ljava/lang/StringBuilder;->append(Ljava/lang/Object;)Ljava/lang/StringBuilder;

    invoke-virtual {v1}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v1

    const-string v2, "Cam6Hdr"

    return-void

    :array_90
    .array-data 1
        0x69t
        0x6dt
        0x78t
        0x34t
        0x37t
        0x31t
        0x0t
    .end array-data
.end method

.method public static isFront(Ljava/lang/Object;)Z
    .registers 3

    instance-of v0, p0, Lcom/oplus/ocs/camera/common/util/CameraRequestTag;

    if-eqz v0, :cond_11

    check-cast p0, Lcom/oplus/ocs/camera/common/util/CameraRequestTag;

    iget-object v0, p0, Lcom/oplus/ocs/camera/common/util/CameraRequestTag;->mCameraType:Ljava/lang/String;

    if-eqz v0, :cond_11

    const-string v1, "front"

    invoke-virtual {v0, v1}, Ljava/lang/String;->startsWith(Ljava/lang/String;)Z

    move-result v0

    return v0

    :cond_11
    const/4 v0, 0x0

    return v0
.end method

.method public static noBeauty(Ljava/lang/Object;)V
    .registers 5

    :try_start_0
    instance-of v0, p0, Landroid/hardware/camera2/CaptureRequest$Builder;

    if-eqz v0, :cond_2e

    check-cast p0, Landroid/hardware/camera2/CaptureRequest$Builder;

    sget-object v0, Lcom/oplus/ocs/camera/compat/Cam6Hdr;->sKeyBeauty:Landroid/hardware/camera2/CaptureRequest$Key;

    if-nez v0, :cond_15

    new-instance v0, Landroid/hardware/camera2/CaptureRequest$Key;

    const-string v1, "com.oneplus.camera2.metadata.FaceBeautyLevel"

    const-class v2, Ljava/lang/Integer;

    invoke-direct {v0, v1, v2}, Landroid/hardware/camera2/CaptureRequest$Key;-><init>(Ljava/lang/String;Ljava/lang/Class;)V

    sput-object v0, Lcom/oplus/ocs/camera/compat/Cam6Hdr;->sKeyBeauty:Landroid/hardware/camera2/CaptureRequest$Key;

    :cond_15
    invoke-virtual {p0, v0}, Landroid/hardware/camera2/CaptureRequest$Builder;->get(Landroid/hardware/camera2/CaptureRequest$Key;)Ljava/lang/Object;

    move-result-object v1

    if-nez v1, :cond_2e

    const/4 v1, 0x0

    invoke-static {v1}, Ljava/lang/Integer;->valueOf(I)Ljava/lang/Integer;

    move-result-object v1

    invoke-virtual {p0, v0, v1}, Landroid/hardware/camera2/CaptureRequest$Builder;->set(Landroid/hardware/camera2/CaptureRequest$Key;Ljava/lang/Object;)V

    sget-boolean v1, Lcom/oplus/ocs/camera/compat/Cam6Hdr;->sBeautyLogged:Z

    if-nez v1, :cond_2e

    const/4 v1, 0x1

    sput-boolean v1, Lcom/oplus/ocs/camera/compat/Cam6Hdr;->sBeautyLogged:Z

    const-string v1, "Cam6Hdr"

    const-string v2, "HAL FaceBeautyLevel = 0 set on requests (stock behaviour with beauty off)"
    :try_end_2e
    .catch Ljava/lang/Throwable; {:try_start_0 .. :try_end_2e} :catch_2f

    :cond_2e
    return-void

    :catch_2f
    move-exception v0

    return-void
.end method
