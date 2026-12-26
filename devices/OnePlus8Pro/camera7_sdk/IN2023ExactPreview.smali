.class public final Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;
.super Ljava/lang/Object;
.source "IN2023ExactPreview.java"


# annotations
.annotation system Ldalvik/annotation/MemberClasses;
    value = {
        Lcom/oplus/ocs/camera/compat/IN2023ExactPreview$Entry;
    }
.end annotation


# static fields
.field private static final frames:Ljava/util/LinkedHashMap;
    .annotation system Ldalvik/annotation/Signature;
        value = {
            "Ljava/util/LinkedHashMap<",
            "Ljava/lang/Long;",
            "Lcom/oplus/ocs/camera/compat/IN2023ExactPreview$Entry;",
            ">;"
        }
    .end annotation
.end field

.field private static logged:Z


# direct methods
.method static constructor <clinit>()V
    .registers 1

    .line 5
    new-instance v0, Ljava/util/LinkedHashMap;

    invoke-direct {v0}, Ljava/util/LinkedHashMap;-><init>()V

    sput-object v0, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;->frames:Ljava/util/LinkedHashMap;

    .line 6
    const/4 v0, 0x0

    sput-boolean v0, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;->logged:Z

    return-void
.end method

.method public constructor <init>()V
    .registers 1

    .line 4
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    return-void
.end method

.method private static api()Ljava/lang/Class;
    .registers 1
    .annotation system Ldalvik/annotation/Signature;
        value = {
            "()",
            "Ljava/lang/Class<",
            "*>;"
        }
    .end annotation

    .annotation system Ldalvik/annotation/Throws;
        value = {
            Ljava/lang/Exception;
        }
    .end annotation

    .line 8
    const-string v0, "com.oplus.hardware.camera2.OplusCaptureResult"

    invoke-static {v0}, Ljava/lang/Class;->forName(Ljava/lang/String;)Ljava/lang/Class;

    move-result-object v0

    return-object v0
.end method

.method public static declared-synchronized attach(Ljava/lang/Object;Ljava/lang/Object;)V
    .registers 11

    const-class v0, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;

    monitor-enter v0

    .line 30
    if-eqz p0, :cond_ea

    if-eqz p1, :cond_ea

    :try_start_7
    invoke-static {}, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;->mode2()Z

    move-result v1

    if-nez v1, :cond_f

    goto/16 :goto_ea

    .line 31
    :cond_f
    invoke-virtual {p0}, Ljava/lang/Object;->getClass()Ljava/lang/Class;

    move-result-object v1

    const-string v2, "mMetadata"

    invoke-virtual {v1, v2}, Ljava/lang/Class;->getField(Ljava/lang/String;)Ljava/lang/reflect/Field;

    move-result-object v1

    invoke-virtual {v1, p0}, Ljava/lang/reflect/Field;->get(Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object v1
    :try_end_1d
    .catch Ljava/lang/Exception; {:try_start_7 .. :try_end_1d} :catch_e2
    .catchall {:try_start_7 .. :try_end_1d} :catchall_e0

    if-eqz v1, :cond_21

    monitor-exit v0

    return-void

    .line 32
    :cond_21
    :try_start_21
    invoke-virtual {p0}, Ljava/lang/Object;->getClass()Ljava/lang/Class;

    move-result-object v1

    const-string v2, "mIdentity"

    invoke-virtual {v1, v2}, Ljava/lang/Class;->getField(Ljava/lang/String;)Ljava/lang/reflect/Field;

    move-result-object v1

    invoke-virtual {v1, p0}, Ljava/lang/reflect/Field;->getLong(Ljava/lang/Object;)J

    move-result-wide v1

    .line 33
    invoke-static {}, Ljava/lang/System;->nanoTime()J

    move-result-wide v3

    invoke-static {v3, v4}, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;->trim(J)V

    sget-object v3, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;->frames:Ljava/util/LinkedHashMap;

    invoke-static {v1, v2}, Ljava/lang/Long;->valueOf(J)Ljava/lang/Long;

    move-result-object v4

    invoke-virtual {v3, v4}, Ljava/util/LinkedHashMap;->get(Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object v3

    check-cast v3, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview$Entry;
    :try_end_42
    .catch Ljava/lang/Exception; {:try_start_21 .. :try_end_42} :catch_e2
    .catchall {:try_start_21 .. :try_end_42} :catchall_e0

    if-nez v3, :cond_46

    monitor-exit v0

    return-void

    .line 34
    :cond_46
    :try_start_46
    invoke-static {}, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;->api()Ljava/lang/Class;

    move-result-object v4

    const-string v5, "isClosed"

    const/4 v6, 0x0

    new-array v7, v6, [Ljava/lang/Class;

    invoke-virtual {v4, v5, v7}, Ljava/lang/Class;->getMethod(Ljava/lang/String;[Ljava/lang/Class;)Ljava/lang/reflect/Method;

    move-result-object v4

    iget-object v5, v3, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview$Entry;->plus:Ljava/lang/Object;

    new-array v7, v6, [Ljava/lang/Object;

    invoke-virtual {v4, v5, v7}, Ljava/lang/reflect/Method;->invoke(Ljava/lang/Object;[Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object v4

    check-cast v4, Ljava/lang/Boolean;

    invoke-virtual {v4}, Ljava/lang/Boolean;->booleanValue()Z

    move-result v4
    :try_end_61
    .catch Ljava/lang/Exception; {:try_start_46 .. :try_end_61} :catch_e2
    .catchall {:try_start_46 .. :try_end_61} :catchall_e0

    if-eqz v4, :cond_65

    monitor-exit v0

    return-void

    .line 35
    :cond_65
    :try_start_65
    invoke-static {}, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;->api()Ljava/lang/Class;

    move-result-object v4

    const-string v5, "getCaptureResult"

    new-array v7, v6, [Ljava/lang/Class;

    invoke-virtual {v4, v5, v7}, Ljava/lang/Class;->getMethod(Ljava/lang/String;[Ljava/lang/Class;)Ljava/lang/reflect/Method;

    move-result-object v4

    iget-object v5, v3, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview$Entry;->plus:Ljava/lang/Object;

    new-array v7, v6, [Ljava/lang/Object;

    invoke-virtual {v4, v5, v7}, Ljava/lang/reflect/Method;->invoke(Ljava/lang/Object;[Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object v4

    .line 36
    const-string v5, "android.hardware.camera2.TotalCaptureResult"

    invoke-static {v5}, Ljava/lang/Class;->forName(Ljava/lang/String;)Ljava/lang/Class;

    move-result-object v5

    invoke-virtual {v5, v4}, Ljava/lang/Class;->isInstance(Ljava/lang/Object;)Z

    move-result v5
    :try_end_83
    .catch Ljava/lang/Exception; {:try_start_65 .. :try_end_83} :catch_e2
    .catchall {:try_start_65 .. :try_end_83} :catchall_e0

    if-nez v5, :cond_87

    monitor-exit v0

    return-void

    .line 37
    :cond_87
    :try_start_87
    invoke-virtual {p0}, Ljava/lang/Object;->getClass()Ljava/lang/Class;

    move-result-object v5

    const-string v7, "mMetadata"

    invoke-virtual {v5, v7}, Ljava/lang/Class;->getField(Ljava/lang/String;)Ljava/lang/reflect/Field;

    move-result-object v5

    invoke-virtual {v5, p0, v4}, Ljava/lang/reflect/Field;->set(Ljava/lang/Object;Ljava/lang/Object;)V

    .line 38
    invoke-virtual {p0}, Ljava/lang/Object;->getClass()Ljava/lang/Class;

    move-result-object v4

    const-string v5, "mOplusCaptureResult"

    invoke-virtual {v4, v5}, Ljava/lang/Class;->getField(Ljava/lang/String;)Ljava/lang/reflect/Field;

    move-result-object v4

    iget-object v5, v3, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview$Entry;->plus:Ljava/lang/Object;

    invoke-virtual {v4, p0, v5}, Ljava/lang/reflect/Field;->set(Ljava/lang/Object;Ljava/lang/Object;)V

    .line 39
    invoke-virtual {p1}, Ljava/lang/Object;->getClass()Ljava/lang/Class;

    move-result-object p0

    const-string v4, "setOplusCaptureResult"

    const/4 v5, 0x1

    new-array v7, v5, [Ljava/lang/Class;

    invoke-static {}, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;->api()Ljava/lang/Class;

    move-result-object v8

    aput-object v8, v7, v6

    invoke-virtual {p0, v4, v7}, Ljava/lang/Class;->getMethod(Ljava/lang/String;[Ljava/lang/Class;)Ljava/lang/reflect/Method;

    move-result-object p0

    new-array v4, v5, [Ljava/lang/Object;

    iget-object v3, v3, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview$Entry;->plus:Ljava/lang/Object;

    aput-object v3, v4, v6

    invoke-virtual {p0, p1, v4}, Ljava/lang/reflect/Method;->invoke(Ljava/lang/Object;[Ljava/lang/Object;)Ljava/lang/Object;

    .line 40
    sget-boolean p0, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;->logged:Z

    if-nez p0, :cond_dd

    sput-boolean v5, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;->logged:Z

    sget-object p0, Ljava/lang/System;->err:Ljava/io/PrintStream;

    new-instance p1, Ljava/lang/StringBuilder;

    invoke-direct {p1}, Ljava/lang/StringBuilder;-><init>()V

    const-string v3, "IN2023ExactPreview: exact SENSOR_TIMESTAMP paired to real preview image: "

    invoke-virtual {p1, v3}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object p1

    invoke-virtual {p1, v1, v2}, Ljava/lang/StringBuilder;->append(J)Ljava/lang/StringBuilder;

    move-result-object p1

    invoke-virtual {p1}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object p1

    invoke-virtual {p0, p1}, Ljava/io/PrintStream;->println(Ljava/lang/String;)V
    :try_end_dd
    .catch Ljava/lang/Exception; {:try_start_87 .. :try_end_dd} :catch_e2
    .catchall {:try_start_87 .. :try_end_dd} :catchall_e0

    .line 41
    :cond_dd
    nop

    .line 42
    monitor-exit v0

    return-void

    .line 29
    :catchall_e0
    move-exception p0

    goto :goto_e8

    .line 41
    :catch_e2
    move-exception p0

    :try_start_e3
    invoke-static {p0}, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;->failure(Ljava/lang/Exception;)Ljava/lang/RuntimeException;

    move-result-object p0

    throw p0
    :try_end_e8
    .catchall {:try_start_e3 .. :try_end_e8} :catchall_e0

    .line 29
    :goto_e8
    monitor-exit v0

    throw p0

    .line 30
    :cond_ea
    :goto_ea
    monitor-exit v0

    return-void
.end method

.method private static close(Lcom/oplus/ocs/camera/compat/IN2023ExactPreview$Entry;)V
    .registers 4
    .annotation system Ldalvik/annotation/Throws;
        value = {
            Ljava/lang/Exception;
        }
    .end annotation

    .line 10
    iget-object v0, p0, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview$Entry;->handle:Ljava/lang/Object;

    if-eqz v0, :cond_20

    invoke-static {}, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;->handleType()Ljava/lang/Class;

    move-result-object v0

    invoke-static {}, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;->handleType()Ljava/lang/Class;

    move-result-object v1

    filled-new-array {v1}, [Ljava/lang/Class;

    move-result-object v1

    const-string v2, "close"

    invoke-virtual {v0, v2, v1}, Ljava/lang/Class;->getMethod(Ljava/lang/String;[Ljava/lang/Class;)Ljava/lang/reflect/Method;

    move-result-object v0

    iget-object p0, p0, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview$Entry;->handle:Ljava/lang/Object;

    filled-new-array {p0}, [Ljava/lang/Object;

    move-result-object p0

    const/4 v1, 0x0

    invoke-virtual {v0, v1, p0}, Ljava/lang/reflect/Method;->invoke(Ljava/lang/Object;[Ljava/lang/Object;)Ljava/lang/Object;

    :cond_20
    return-void
.end method

.method private static failure(Ljava/lang/Exception;)Ljava/lang/RuntimeException;
    .registers 3

    .line 16
    instance-of v0, p0, Ljava/lang/reflect/InvocationTargetException;

    if-eqz v0, :cond_12

    move-object v0, p0

    check-cast v0, Ljava/lang/reflect/InvocationTargetException;

    invoke-virtual {v0}, Ljava/lang/reflect/InvocationTargetException;->getCause()Ljava/lang/Throwable;

    move-result-object v0

    instance-of v1, v0, Ljava/lang/RuntimeException;

    if-eqz v1, :cond_12

    check-cast v0, Ljava/lang/RuntimeException;

    return-object v0

    :cond_12
    new-instance v0, Ljava/lang/RuntimeException;

    invoke-direct {v0, p0}, Ljava/lang/RuntimeException;-><init>(Ljava/lang/Throwable;)V

    return-object v0
.end method

.method private static handleType()Ljava/lang/Class;
    .registers 1
    .annotation system Ldalvik/annotation/Signature;
        value = {
            "()",
            "Ljava/lang/Class<",
            "*>;"
        }
    .end annotation

    .annotation system Ldalvik/annotation/Throws;
        value = {
            Ljava/lang/Exception;
        }
    .end annotation

    .line 9
    const-string v0, "com.oplus.hardware.camera2.OplusCaptureResult$CloseHandle"

    invoke-static {v0}, Ljava/lang/Class;->forName(Ljava/lang/String;)Ljava/lang/Class;

    move-result-object v0

    return-object v0
.end method

.method private static mode2()Z
    .registers 4
    .annotation system Ldalvik/annotation/Throws;
        value = {
            Ljava/lang/Exception;
        }
    .end annotation

    .line 11
    const-string v0, "com.oplus.ocs.camera.consumer.apsAdapter.config.AlgoSwitchConfig"

    invoke-static {v0}, Ljava/lang/Class;->forName(Ljava/lang/String;)Ljava/lang/Class;

    move-result-object v0

    const/4 v1, 0x0

    new-array v2, v1, [Ljava/lang/Class;

    const-string v3, "getApsMode"

    invoke-virtual {v0, v3, v2}, Ljava/lang/Class;->getMethod(Ljava/lang/String;[Ljava/lang/Class;)Ljava/lang/reflect/Method;

    move-result-object v0

    const/4 v2, 0x0

    new-array v3, v1, [Ljava/lang/Object;

    invoke-virtual {v0, v2, v3}, Ljava/lang/reflect/Method;->invoke(Ljava/lang/Object;[Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object v0

    check-cast v0, Ljava/lang/Integer;

    invoke-virtual {v0}, Ljava/lang/Integer;->intValue()I

    move-result v0

    const/4 v2, 0x2

    if-ne v0, v2, :cond_20

    const/4 v1, 0x1

    :cond_20
    return v1
.end method

.method public static declared-synchronized record(Ljava/lang/Object;)V
    .registers 14

    const-class v0, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;

    monitor-enter v0

    .line 19
    if-eqz p0, :cond_bc

    :try_start_5
    invoke-static {}, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;->mode2()Z

    move-result v1

    if-eqz v1, :cond_bc

    invoke-static {}, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;->api()Ljava/lang/Class;

    move-result-object v1

    const-string v2, "isClosed"

    const/4 v3, 0x0

    new-array v4, v3, [Ljava/lang/Class;

    invoke-virtual {v1, v2, v4}, Ljava/lang/Class;->getMethod(Ljava/lang/String;[Ljava/lang/Class;)Ljava/lang/reflect/Method;

    move-result-object v1

    new-array v2, v3, [Ljava/lang/Object;

    invoke-virtual {v1, p0, v2}, Ljava/lang/reflect/Method;->invoke(Ljava/lang/Object;[Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object v1

    check-cast v1, Ljava/lang/Boolean;

    invoke-virtual {v1}, Ljava/lang/Boolean;->booleanValue()Z

    move-result v1

    if-eqz v1, :cond_28

    goto/16 :goto_bc

    .line 20
    :cond_28
    invoke-static {}, Ljava/lang/System;->nanoTime()J

    move-result-wide v1

    invoke-static {v1, v2}, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;->trim(J)V

    .line 21
    invoke-static {}, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;->api()Ljava/lang/Class;

    move-result-object v4

    const-string v5, "getTimestamp"

    new-array v6, v3, [Ljava/lang/Class;

    invoke-virtual {v4, v5, v6}, Ljava/lang/Class;->getMethod(Ljava/lang/String;[Ljava/lang/Class;)Ljava/lang/reflect/Method;

    move-result-object v4

    new-array v5, v3, [Ljava/lang/Object;

    invoke-virtual {v4, p0, v5}, Ljava/lang/reflect/Method;->invoke(Ljava/lang/Object;[Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object v4

    check-cast v4, Ljava/lang/Long;

    invoke-virtual {v4}, Ljava/lang/Long;->longValue()J

    move-result-wide v4
    :try_end_47
    .catch Ljava/lang/Exception; {:try_start_5 .. :try_end_47} :catch_b4
    .catchall {:try_start_5 .. :try_end_47} :catchall_b2

    const-wide/16 v6, 0x0

    cmp-long v6, v4, v6

    if-gtz v6, :cond_4f

    monitor-exit v0

    return-void

    .line 22
    :cond_4f
    :try_start_4f
    sget-object v6, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;->frames:Ljava/util/LinkedHashMap;

    invoke-static {v4, v5}, Ljava/lang/Long;->valueOf(J)Ljava/lang/Long;

    move-result-object v7

    invoke-virtual {v6, v7}, Ljava/util/LinkedHashMap;->get(Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object v7

    check-cast v7, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview$Entry;

    if-eqz v7, :cond_63

    iget-object v8, v7, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview$Entry;->plus:Ljava/lang/Object;
    :try_end_5f
    .catch Ljava/lang/Exception; {:try_start_4f .. :try_end_5f} :catch_b4
    .catchall {:try_start_4f .. :try_end_5f} :catchall_b2

    if-ne v8, p0, :cond_63

    monitor-exit v0

    return-void

    .line 23
    :cond_63
    nop

    .line 24
    :try_start_64
    invoke-static {}, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;->api()Ljava/lang/Class;

    move-result-object v8

    const-string v9, "isCloseable"

    new-array v10, v3, [Ljava/lang/Class;

    invoke-virtual {v8, v9, v10}, Ljava/lang/Class;->getMethod(Ljava/lang/String;[Ljava/lang/Class;)Ljava/lang/reflect/Method;

    move-result-object v8

    new-array v9, v3, [Ljava/lang/Object;

    invoke-virtual {v8, p0, v9}, Ljava/lang/reflect/Method;->invoke(Ljava/lang/Object;[Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object v8

    check-cast v8, Ljava/lang/Boolean;

    invoke-virtual {v8}, Ljava/lang/Boolean;->booleanValue()Z

    move-result v8

    if-eqz v8, :cond_9a

    invoke-static {}, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;->api()Ljava/lang/Class;

    move-result-object v8

    const-string v9, "addResultRefCount"

    const/4 v10, 0x1

    new-array v11, v10, [Ljava/lang/Class;

    const-class v12, Ljava/lang/String;

    aput-object v12, v11, v3

    invoke-virtual {v8, v9, v11}, Ljava/lang/Class;->getMethod(Ljava/lang/String;[Ljava/lang/Class;)Ljava/lang/reflect/Method;

    move-result-object v8

    new-array v9, v10, [Ljava/lang/Object;

    const-string v10, "IN2023ExactPreview"

    aput-object v10, v9, v3

    invoke-virtual {v8, p0, v9}, Ljava/lang/reflect/Method;->invoke(Ljava/lang/Object;[Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object v3

    goto :goto_9b

    :cond_9a
    const/4 v3, 0x0

    .line 25
    :goto_9b
    new-instance v8, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview$Entry;

    invoke-direct {v8, p0, v3, v1, v2}, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview$Entry;-><init>(Ljava/lang/Object;Ljava/lang/Object;J)V

    invoke-static {v4, v5}, Ljava/lang/Long;->valueOf(J)Ljava/lang/Long;

    move-result-object p0

    invoke-virtual {v6, p0, v8}, Ljava/util/LinkedHashMap;->put(Ljava/lang/Object;Ljava/lang/Object;)Ljava/lang/Object;

    if-eqz v7, :cond_ac

    invoke-static {v7}, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;->close(Lcom/oplus/ocs/camera/compat/IN2023ExactPreview$Entry;)V

    :cond_ac
    invoke-static {v1, v2}, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;->trim(J)V
    :try_end_af
    .catch Ljava/lang/Exception; {:try_start_64 .. :try_end_af} :catch_b4
    .catchall {:try_start_64 .. :try_end_af} :catchall_b2

    .line 26
    nop

    .line 27
    monitor-exit v0

    return-void

    .line 18
    :catchall_b2
    move-exception p0

    goto :goto_ba

    .line 26
    :catch_b4
    move-exception p0

    :try_start_b5
    invoke-static {p0}, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;->failure(Ljava/lang/Exception;)Ljava/lang/RuntimeException;

    move-result-object p0

    throw p0
    :try_end_ba
    .catchall {:try_start_b5 .. :try_end_ba} :catchall_b2

    .line 18
    :goto_ba
    monitor-exit v0

    throw p0

    .line 19
    :cond_bc
    :goto_bc
    monitor-exit v0

    return-void
.end method

.method private static trim(J)V
    .registers 8
    .annotation system Ldalvik/annotation/Throws;
        value = {
            Ljava/lang/Exception;
        }
    .end annotation

    .line 13
    sget-object v0, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;->frames:Ljava/util/LinkedHashMap;

    invoke-virtual {v0}, Ljava/util/LinkedHashMap;->entrySet()Ljava/util/Set;

    move-result-object v0

    invoke-interface {v0}, Ljava/util/Set;->iterator()Ljava/util/Iterator;

    move-result-object v0

    .line 14
    :cond_a
    :goto_a
    invoke-interface {v0}, Ljava/util/Iterator;->hasNext()Z

    move-result v1

    if-eqz v1, :cond_38

    invoke-interface {v0}, Ljava/util/Iterator;->next()Ljava/lang/Object;

    move-result-object v1

    check-cast v1, Ljava/util/Map$Entry;

    invoke-interface {v1}, Ljava/util/Map$Entry;->getValue()Ljava/lang/Object;

    move-result-object v1

    check-cast v1, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview$Entry;

    iget-wide v2, v1, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview$Entry;->recorded:J

    sub-long v2, p0, v2

    const-wide/32 v4, 0x2cb41780

    cmp-long v2, v2, v4

    if-gtz v2, :cond_31

    sget-object v2, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;->frames:Ljava/util/LinkedHashMap;

    invoke-virtual {v2}, Ljava/util/LinkedHashMap;->size()I

    move-result v2

    const/16 v3, 0x10

    if-le v2, v3, :cond_a

    :cond_31
    invoke-static {v1}, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;->close(Lcom/oplus/ocs/camera/compat/IN2023ExactPreview$Entry;)V

    invoke-interface {v0}, Ljava/util/Iterator;->remove()V

    goto :goto_a

    .line 15
    :cond_38
    return-void
.end method
