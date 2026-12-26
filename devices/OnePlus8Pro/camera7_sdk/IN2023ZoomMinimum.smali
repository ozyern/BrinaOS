.class public final Lcom/oplus/ocs/camera/compat/IN2023ZoomMinimum;
.super Ljava/lang/Object;
.source "IN2023ZoomMinimum.java"


# static fields
.field private static attempted:Z

.field private static minimum:Ljava/lang/Float;


# direct methods
.method public constructor <init>()V
    .registers 1

    .line 2
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    return-void
.end method

.method public static declared-synchronized clamp(Ljava/lang/Float;Ljava/lang/String;)Ljava/lang/Float;
    .registers 11

    const-class v0, Lcom/oplus/ocs/camera/compat/IN2023ZoomMinimum;

    monitor-enter v0

    .line 5
    if-eqz p0, :cond_fc

    :try_start_5
    const-string v1, "rear_sat"

    invoke-virtual {v1, p1}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v1

    if-eqz v1, :cond_fc

    invoke-virtual {p0}, Ljava/lang/Float;->floatValue()F

    move-result v1

    const/4 v2, 0x0

    cmpg-float v1, v1, v2

    if-lez v1, :cond_fc

    invoke-virtual {p0}, Ljava/lang/Float;->floatValue()F

    move-result v1

    const/high16 v3, 0x3f800000    # 1.0f

    cmpl-float v1, v1, v3

    if-ltz v1, :cond_22

    goto/16 :goto_fc

    .line 6
    :cond_22
    sget-boolean v1, Lcom/oplus/ocs/camera/compat/IN2023ZoomMinimum;->attempted:Z

    if-nez v1, :cond_e3

    const/4 v1, 0x1

    sput-boolean v1, Lcom/oplus/ocs/camera/compat/IN2023ZoomMinimum;->attempted:Z
    :try_end_29
    .catchall {:try_start_5 .. :try_end_29} :catchall_f9

    .line 7
    :try_start_29
    const-string v4, "com.oplus.ocs.camera.producer.info.CameraCharacteristicsHelper"

    invoke-static {v4}, Ljava/lang/Class;->forName(Ljava/lang/String;)Ljava/lang/Class;

    move-result-object v4

    .line 8
    const-string v5, "getCameraCharacteristicsWrapper"

    new-array v6, v1, [Ljava/lang/Class;

    const-class v7, Ljava/lang/String;

    const/4 v8, 0x0

    aput-object v7, v6, v8

    invoke-virtual {v4, v5, v6}, Ljava/lang/Class;->getMethod(Ljava/lang/String;[Ljava/lang/Class;)Ljava/lang/reflect/Method;

    move-result-object v4

    filled-new-array {p1}, [Ljava/lang/Object;

    move-result-object p1

    const/4 v5, 0x0

    invoke-virtual {v4, v5, p1}, Ljava/lang/reflect/Method;->invoke(Ljava/lang/Object;[Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object p1

    .line 9
    invoke-virtual {p1}, Ljava/lang/Object;->getClass()Ljava/lang/Class;

    move-result-object v4

    const-string v5, "get"

    new-array v6, v8, [Ljava/lang/Class;

    invoke-virtual {v4, v5, v6}, Ljava/lang/Class;->getMethod(Ljava/lang/String;[Ljava/lang/Class;)Ljava/lang/reflect/Method;

    move-result-object v4

    new-array v5, v8, [Ljava/lang/Object;

    invoke-virtual {v4, p1, v5}, Ljava/lang/reflect/Method;->invoke(Ljava/lang/Object;[Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object p1

    .line 10
    const-string v4, "android.hardware.camera2.CameraCharacteristics$Key"

    invoke-static {v4}, Ljava/lang/Class;->forName(Ljava/lang/String;)Ljava/lang/Class;

    move-result-object v4

    .line 11
    const/4 v5, 0x2

    new-array v6, v5, [Ljava/lang/Class;

    const-class v7, Ljava/lang/String;

    aput-object v7, v6, v8

    const-class v7, Ljava/lang/Class;

    aput-object v7, v6, v1

    invoke-virtual {v4, v6}, Ljava/lang/Class;->getConstructor([Ljava/lang/Class;)Ljava/lang/reflect/Constructor;

    move-result-object v6

    new-array v5, v5, [Ljava/lang/Object;

    const-string v7, "com.oneplus.camera2.staticMeta.availableMinDigitalZoom"

    aput-object v7, v5, v8

    const-class v7, Ljava/lang/Float;

    aput-object v7, v5, v1

    invoke-virtual {v6, v5}, Ljava/lang/reflect/Constructor;->newInstance([Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object v1

    .line 12
    invoke-virtual {p1}, Ljava/lang/Object;->getClass()Ljava/lang/Class;

    move-result-object v5

    const-string v6, "get"

    filled-new-array {v4}, [Ljava/lang/Class;

    move-result-object v4

    invoke-virtual {v5, v6, v4}, Ljava/lang/Class;->getMethod(Ljava/lang/String;[Ljava/lang/Class;)Ljava/lang/reflect/Method;

    move-result-object v4

    filled-new-array {v1}, [Ljava/lang/Object;

    move-result-object v1

    invoke-virtual {v4, p1, v1}, Ljava/lang/reflect/Method;->invoke(Ljava/lang/Object;[Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object p1

    .line 13
    instance-of v1, p1, Ljava/lang/Float;

    if-eqz v1, :cond_e2

    move-object v1, p1

    check-cast v1, Ljava/lang/Float;

    invoke-virtual {v1}, Ljava/lang/Float;->floatValue()F

    move-result v1

    cmpl-float v1, v1, v2

    if-lez v1, :cond_e2

    move-object v1, p1

    check-cast v1, Ljava/lang/Float;

    invoke-virtual {v1}, Ljava/lang/Float;->floatValue()F

    move-result v1

    cmpg-float v1, v1, v3

    if-gez v1, :cond_e2

    check-cast p1, Ljava/lang/Float;

    sput-object p1, Lcom/oplus/ocs/camera/compat/IN2023ZoomMinimum;->minimum:Ljava/lang/Float;

    sget-object p1, Ljava/lang/System;->err:Ljava/io/PrintStream;

    new-instance v1, Ljava/lang/StringBuilder;

    invoke-direct {v1}, Ljava/lang/StringBuilder;-><init>()V

    const-string v2, "IN2023ZoomMinimum: actual rear_sat hardware minimum="

    invoke-virtual {v1, v2}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v1

    sget-object v2, Lcom/oplus/ocs/camera/compat/IN2023ZoomMinimum;->minimum:Ljava/lang/Float;

    invoke-virtual {v1, v2}, Ljava/lang/StringBuilder;->append(Ljava/lang/Object;)Ljava/lang/StringBuilder;

    move-result-object v1

    invoke-virtual {v1}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v1

    invoke-virtual {p1, v1}, Ljava/io/PrintStream;->println(Ljava/lang/String;)V
    :try_end_c8
    .catch Ljava/lang/Exception; {:try_start_29 .. :try_end_c8} :catch_c9
    .catchall {:try_start_29 .. :try_end_c8} :catchall_f9

    goto :goto_e2

    .line 14
    :catch_c9
    move-exception p1

    :try_start_ca
    sget-object v1, Ljava/lang/System;->err:Ljava/io/PrintStream;

    new-instance v2, Ljava/lang/StringBuilder;

    invoke-direct {v2}, Ljava/lang/StringBuilder;-><init>()V

    const-string v3, "IN2023ZoomMinimum: characteristics unavailable; unchanged "

    invoke-virtual {v2, v3}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v2

    invoke-virtual {v2, p1}, Ljava/lang/StringBuilder;->append(Ljava/lang/Object;)Ljava/lang/StringBuilder;

    move-result-object p1

    invoke-virtual {p1}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object p1

    invoke-virtual {v1, p1}, Ljava/io/PrintStream;->println(Ljava/lang/String;)V

    :cond_e2
    :goto_e2
    nop

    .line 15
    :cond_e3
    sget-object p1, Lcom/oplus/ocs/camera/compat/IN2023ZoomMinimum;->minimum:Ljava/lang/Float;

    if-eqz p1, :cond_f7

    invoke-virtual {p0}, Ljava/lang/Float;->floatValue()F

    move-result p1

    sget-object v1, Lcom/oplus/ocs/camera/compat/IN2023ZoomMinimum;->minimum:Ljava/lang/Float;

    invoke-virtual {v1}, Ljava/lang/Float;->floatValue()F

    move-result v1

    cmpg-float p1, p1, v1

    if-gez p1, :cond_f7

    sget-object p0, Lcom/oplus/ocs/camera/compat/IN2023ZoomMinimum;->minimum:Ljava/lang/Float;
    :try_end_f7
    .catchall {:try_start_ca .. :try_end_f7} :catchall_f9

    :cond_f7
    monitor-exit v0

    return-object p0

    .line 4
    :catchall_f9
    move-exception p0

    monitor-exit v0

    throw p0

    .line 5
    :cond_fc
    :goto_fc
    monitor-exit v0

    return-object p0
.end method
