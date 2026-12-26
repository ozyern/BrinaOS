.class public final Lcom/oplus/ocs/camera/compat/IN2023FreshDecision;
.super Ljava/lang/Object;
.source "IN2023FreshDecision.java"


# static fields
.field private static final lastValid:Ljava/util/WeakHashMap;
    .annotation system Ldalvik/annotation/Signature;
        value = {
            "Ljava/util/WeakHashMap<",
            "Ljava/lang/Object;",
            "Ljava/lang/Long;",
            ">;"
        }
    .end annotation
.end field


# direct methods
.method static constructor <clinit>()V
    .registers 1

    .line 4
    new-instance v0, Ljava/util/WeakHashMap;

    invoke-direct {v0}, Ljava/util/WeakHashMap;-><init>()V

    sput-object v0, Lcom/oplus/ocs/camera/compat/IN2023FreshDecision;->lastValid:Ljava/util/WeakHashMap;

    return-void
.end method

.method public constructor <init>()V
    .registers 1

    .line 3
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    return-void
.end method

.method public static declared-synchronized preserve(Ljava/lang/Object;Ljava/lang/Object;)Z
    .registers 8

    const-class v0, Lcom/oplus/ocs/camera/compat/IN2023FreshDecision;

    monitor-enter v0

    .line 7
    :try_start_3
    invoke-static {}, Ljava/lang/System;->nanoTime()J

    move-result-wide v1

    .line 8
    const/4 v3, 0x0

    if-eqz p1, :cond_2b

    .line 9
    invoke-virtual {p1}, Ljava/lang/Object;->getClass()Ljava/lang/Class;

    move-result-object v4

    const-string v5, "mCameraId"

    invoke-virtual {v4, v5}, Ljava/lang/Class;->getField(Ljava/lang/String;)Ljava/lang/reflect/Field;

    move-result-object v4

    invoke-virtual {v4, p1}, Ljava/lang/reflect/Field;->getInt(Ljava/lang/Object;)I

    move-result p1

    .line 10
    if-ltz p1, :cond_24

    sget-object p1, Lcom/oplus/ocs/camera/compat/IN2023FreshDecision;->lastValid:Ljava/util/WeakHashMap;

    invoke-static {v1, v2}, Ljava/lang/Long;->valueOf(J)Ljava/lang/Long;

    move-result-object v1

    invoke-virtual {p1, p0, v1}, Ljava/util/WeakHashMap;->put(Ljava/lang/Object;Ljava/lang/Object;)Ljava/lang/Object;

    goto :goto_29

    :cond_24
    sget-object p1, Lcom/oplus/ocs/camera/compat/IN2023FreshDecision;->lastValid:Ljava/util/WeakHashMap;

    invoke-virtual {p1, p0}, Ljava/util/WeakHashMap;->remove(Ljava/lang/Object;)Ljava/lang/Object;
    :try_end_29
    .catch Ljava/lang/ReflectiveOperationException; {:try_start_3 .. :try_end_29} :catch_8d
    .catchall {:try_start_3 .. :try_end_29} :catchall_8b

    .line 11
    :goto_29
    monitor-exit v0

    return v3

    .line 13
    :cond_2b
    :try_start_2b
    sget-object p1, Lcom/oplus/ocs/camera/compat/IN2023FreshDecision;->lastValid:Ljava/util/WeakHashMap;

    invoke-virtual {p1, p0}, Ljava/util/WeakHashMap;->get(Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object p1

    check-cast p1, Ljava/lang/Long;

    if-eqz p1, :cond_89

    invoke-virtual {p1}, Ljava/lang/Long;->longValue()J

    move-result-wide v4

    sub-long/2addr v1, v4

    const-wide/32 v4, 0x2cb41780

    cmp-long p1, v1, v4

    if-lez p1, :cond_42

    goto :goto_89

    .line 14
    :cond_42
    const-string p1, "com.oplus.ocs.camera.consumer.apsAdapter.config.AlgoSwitchConfig"

    invoke-static {p1}, Ljava/lang/Class;->forName(Ljava/lang/String;)Ljava/lang/Class;

    move-result-object p1

    const-string v1, "getApsMode"

    new-array v2, v3, [Ljava/lang/Class;

    invoke-virtual {p1, v1, v2}, Ljava/lang/Class;->getMethod(Ljava/lang/String;[Ljava/lang/Class;)Ljava/lang/reflect/Method;

    move-result-object p1

    new-array v1, v3, [Ljava/lang/Object;

    const/4 v2, 0x0

    invoke-virtual {p1, v2, v1}, Ljava/lang/reflect/Method;->invoke(Ljava/lang/Object;[Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object p1

    .line 15
    check-cast p1, Ljava/lang/Integer;

    invoke-virtual {p1}, Ljava/lang/Integer;->intValue()I

    move-result p1
    :try_end_5d
    .catch Ljava/lang/ReflectiveOperationException; {:try_start_2b .. :try_end_5d} :catch_8d
    .catchall {:try_start_2b .. :try_end_5d} :catchall_8b

    const/4 v1, 0x2

    if-eq p1, v1, :cond_62

    monitor-exit v0

    return v3

    .line 16
    :cond_62
    :try_start_62
    invoke-virtual {p0}, Ljava/lang/Object;->getClass()Ljava/lang/Class;

    move-result-object p1

    const-string v1, "mPreviewDecisionResult"

    invoke-virtual {p1, v1}, Ljava/lang/Class;->getDeclaredField(Ljava/lang/String;)Ljava/lang/reflect/Field;

    move-result-object p1

    const/4 v1, 0x1

    invoke-virtual {p1, v1}, Ljava/lang/reflect/Field;->setAccessible(Z)V

    .line 17
    invoke-virtual {p1, p0}, Ljava/lang/reflect/Field;->get(Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object p0

    .line 18
    if-eqz p0, :cond_87

    invoke-virtual {p0}, Ljava/lang/Object;->getClass()Ljava/lang/Class;

    move-result-object p1

    const-string v2, "mCameraId"

    invoke-virtual {p1, v2}, Ljava/lang/Class;->getField(Ljava/lang/String;)Ljava/lang/reflect/Field;

    move-result-object p1

    invoke-virtual {p1, p0}, Ljava/lang/reflect/Field;->getInt(Ljava/lang/Object;)I

    move-result p0
    :try_end_84
    .catch Ljava/lang/ReflectiveOperationException; {:try_start_62 .. :try_end_84} :catch_8d
    .catchall {:try_start_62 .. :try_end_84} :catchall_8b

    if-ltz p0, :cond_87

    move v3, v1

    :cond_87
    monitor-exit v0

    return v3

    .line 13
    :cond_89
    :goto_89
    monitor-exit v0

    return v3

    .line 6
    :catchall_8b
    move-exception p0

    goto :goto_94

    .line 19
    :catch_8d
    move-exception p0

    :try_start_8e
    new-instance p1, Ljava/lang/RuntimeException;

    invoke-direct {p1, p0}, Ljava/lang/RuntimeException;-><init>(Ljava/lang/Throwable;)V

    throw p1
    :try_end_94
    .catchall {:try_start_8e .. :try_end_94} :catchall_8b

    .line 6
    :goto_94
    monitor-exit v0

    throw p0
.end method
