.class public final Lcom/oplus/ocs/camera/compat/IN2023DngBlackLevel;
.super Ljava/lang/Object;
.source "IN2023DngBlackLevel.java"


# direct methods
.method public constructor <init>()V
    .registers 1

    .line 4
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    return-void
.end method

.method public static fix([BLjava/lang/String;)[B
    .registers 22

    .line 13
    move-object/from16 v1, p0

    if-eqz v1, :cond_129

    const-string v0, "rear_main"

    move-object/from16 v2, p1

    invoke-virtual {v0, v2}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v0

    if-eqz v0, :cond_129

    array-length v0, v1

    const/16 v2, 0x10

    if-ge v0, v2, :cond_15

    goto/16 :goto_129

    .line 15
    :cond_15
    const/4 v0, 0x0

    :try_start_16
    aget-byte v2, v1, v0

    const/16 v3, 0x49

    if-ne v2, v3, :cond_126

    const/4 v2, 0x1

    aget-byte v2, v1, v2

    if-ne v2, v3, :cond_126

    const/4 v2, 0x2

    invoke-static {v1, v2}, Lcom/oplus/ocs/camera/compat/IN2023DngBlackLevel;->u16([BI)I

    move-result v3

    const/16 v4, 0x2a

    if-eq v3, v4, :cond_2c

    goto/16 :goto_126

    .line 16
    :cond_2c
    const/4 v3, 0x4

    invoke-static {v1, v3}, Lcom/oplus/ocs/camera/compat/IN2023DngBlackLevel;->u32([BI)J

    move-result-wide v4

    .line 17
    const-wide/16 v6, 0x8

    cmp-long v8, v4, v6

    if-ltz v8, :cond_125

    array-length v8, v1

    sub-int/2addr v8, v2

    int-to-long v8, v8

    cmp-long v8, v4, v8

    if-lez v8, :cond_40

    goto/16 :goto_125

    .line 18
    :cond_40
    long-to-int v4, v4

    invoke-static {v1, v4}, Lcom/oplus/ocs/camera/compat/IN2023DngBlackLevel;->u16([BI)I

    move-result v5

    .line 19
    int-to-long v8, v4

    const-wide/16 v10, 0x2

    add-long/2addr v8, v10

    const-wide/16 v10, 0xc

    int-to-long v12, v5

    mul-long/2addr v12, v10

    add-long/2addr v8, v12

    const-wide/16 v10, 0x4

    add-long/2addr v8, v10

    array-length v12, v1

    int-to-long v12, v12

    cmp-long v8, v8, v12

    if-lez v8, :cond_58

    return-object v1

    .line 20
    :cond_58
    nop

    .line 21
    nop

    .line 22
    const/4 v8, -0x1

    const-wide/16 v12, -0x1

    move v9, v0

    move v0, v8

    move-wide v14, v12

    move-wide/from16 v16, v14

    :goto_62
    if-ge v9, v5, :cond_c9

    .line 23
    add-int/lit8 v18, v4, 0x2

    mul-int/lit8 v19, v9, 0xc

    add-int v2, v18, v19

    invoke-static {v1, v2}, Lcom/oplus/ocs/camera/compat/IN2023DngBlackLevel;->u16([BI)I

    move-result v3

    .line 24
    const/16 v6, 0x100

    if-ne v3, v6, :cond_78

    invoke-static {v1, v2}, Lcom/oplus/ocs/camera/compat/IN2023DngBlackLevel;->scalar([BI)J

    move-result-wide v2

    move-wide v12, v2

    goto :goto_c2

    .line 25
    :cond_78
    const/16 v6, 0x101

    if-ne v3, v6, :cond_82

    invoke-static {v1, v2}, Lcom/oplus/ocs/camera/compat/IN2023DngBlackLevel;->scalar([BI)J

    move-result-wide v2

    move-wide v14, v2

    goto :goto_c2

    .line 26
    :cond_82
    const v6, 0xc61d

    if-ne v3, v6, :cond_8e

    invoke-static {v1, v2}, Lcom/oplus/ocs/camera/compat/IN2023DngBlackLevel;->scalar([BI)J

    move-result-wide v2

    move-wide/from16 v16, v2

    goto :goto_c2

    .line 27
    :cond_8e
    const v6, 0xc61a

    if-ne v3, v6, :cond_c2

    .line 28
    if-ne v0, v8, :cond_c1

    add-int/lit8 v0, v2, 0x2

    invoke-static {v1, v0}, Lcom/oplus/ocs/camera/compat/IN2023DngBlackLevel;->u16([BI)I

    move-result v0

    const/4 v3, 0x5

    if-ne v0, v3, :cond_c1

    add-int/lit8 v0, v2, 0x4

    invoke-static {v1, v0}, Lcom/oplus/ocs/camera/compat/IN2023DngBlackLevel;->u32([BI)J

    move-result-wide v6

    cmp-long v0, v6, v10

    if-eqz v0, :cond_a9

    goto :goto_c1

    .line 29
    :cond_a9
    add-int/lit8 v2, v2, 0x8

    invoke-static {v1, v2}, Lcom/oplus/ocs/camera/compat/IN2023DngBlackLevel;->u32([BI)J

    move-result-wide v2

    .line 30
    const-wide/16 v6, 0x8

    cmp-long v0, v2, v6

    if-ltz v0, :cond_c0

    array-length v0, v1

    add-int/lit8 v0, v0, -0x20

    int-to-long v6, v0

    cmp-long v0, v2, v6

    if-lez v0, :cond_be

    goto :goto_c0

    .line 31
    :cond_be
    long-to-int v0, v2

    goto :goto_c2

    .line 30
    :cond_c0
    :goto_c0
    return-object v1

    .line 28
    :cond_c1
    :goto_c1
    return-object v1

    .line 22
    :cond_c2
    :goto_c2
    add-int/lit8 v9, v9, 0x1

    const/4 v2, 0x2

    const/4 v3, 0x4

    const-wide/16 v6, 0x8

    goto :goto_62

    .line 34
    :cond_c9
    const-wide/16 v2, 0xfa0

    cmp-long v2, v12, v2

    if-nez v2, :cond_124

    const-wide/16 v2, 0xbb8

    cmp-long v2, v14, v2

    if-nez v2, :cond_124

    const-wide/16 v2, 0x3ff

    cmp-long v2, v16, v2

    if-nez v2, :cond_124

    if-gez v0, :cond_de

    goto :goto_124

    .line 35
    :cond_de
    const/4 v2, 0x0

    :goto_df
    const/4 v3, 0x4

    if-ge v2, v3, :cond_108

    .line 36
    mul-int/lit8 v3, v2, 0x8

    add-int/2addr v3, v0

    invoke-static {v1, v3}, Lcom/oplus/ocs/camera/compat/IN2023DngBlackLevel;->u32([BI)J

    move-result-wide v4

    add-int/lit8 v3, v3, 0x4

    invoke-static {v1, v3}, Lcom/oplus/ocs/camera/compat/IN2023DngBlackLevel;->u32([BI)J

    move-result-wide v6

    .line 37
    const-wide/16 v8, 0x0

    cmp-long v3, v6, v8

    if-eqz v3, :cond_107

    const-wide/16 v8, 0x3f

    mul-long/2addr v8, v6

    cmp-long v3, v4, v8

    if-eqz v3, :cond_104

    const-wide/16 v8, 0x40

    mul-long/2addr v6, v8

    cmp-long v3, v4, v6

    if-eqz v3, :cond_104

    goto :goto_107

    .line 35
    :cond_104
    add-int/lit8 v2, v2, 0x1

    goto :goto_df

    .line 37
    :cond_107
    :goto_107
    return-object v1

    .line 39
    :cond_108
    invoke-virtual/range {p0 .. p0}, [B->clone()Ljava/lang/Object;

    move-result-object v2

    check-cast v2, [B

    .line 40
    const/4 v3, 0x0

    :goto_10f
    const/4 v4, 0x4

    if-ge v3, v4, :cond_123

    const/4 v5, 0x0

    :goto_113
    if-ge v5, v4, :cond_11f

    mul-int/lit8 v6, v3, 0x8

    add-int/2addr v6, v0

    add-int/2addr v6, v5

    const/4 v7, 0x0

    aput-byte v7, v2, v6
    :try_end_11c
    .catch Ljava/lang/IndexOutOfBoundsException; {:try_start_16 .. :try_end_11c} :catch_127

    add-int/lit8 v5, v5, 0x1

    goto :goto_113

    :cond_11f
    const/4 v7, 0x0

    add-int/lit8 v3, v3, 0x1

    goto :goto_10f

    .line 41
    :cond_123
    return-object v2

    .line 34
    :cond_124
    :goto_124
    return-object v1

    .line 17
    :cond_125
    :goto_125
    return-object v1

    .line 15
    :cond_126
    :goto_126
    return-object v1

    .line 42
    :catch_127
    move-exception v0

    return-object v1

    .line 13
    :cond_129
    :goto_129
    return-object v1
.end method

.method private static scalar([BI)J
    .registers 6

    .line 8
    add-int/lit8 v0, p1, 0x4

    invoke-static {p0, v0}, Lcom/oplus/ocs/camera/compat/IN2023DngBlackLevel;->u32([BI)J

    move-result-wide v0

    const-wide/16 v2, 0x1

    cmp-long v0, v0, v2

    const-wide/16 v1, -0x1

    if-eqz v0, :cond_f

    return-wide v1

    .line 9
    :cond_f
    add-int/lit8 v0, p1, 0x2

    invoke-static {p0, v0}, Lcom/oplus/ocs/camera/compat/IN2023DngBlackLevel;->u16([BI)I

    move-result v0

    .line 10
    const/4 v3, 0x3

    if-ne v0, v3, :cond_20

    add-int/lit8 p1, p1, 0x8

    invoke-static {p0, p1}, Lcom/oplus/ocs/camera/compat/IN2023DngBlackLevel;->u16([BI)I

    move-result p0

    int-to-long v1, p0

    goto :goto_29

    :cond_20
    const/4 v3, 0x4

    if-ne v0, v3, :cond_29

    add-int/lit8 p1, p1, 0x8

    invoke-static {p0, p1}, Lcom/oplus/ocs/camera/compat/IN2023DngBlackLevel;->u32([BI)J

    move-result-wide v1

    :cond_29
    :goto_29
    return-wide v1
.end method

.method private static u16([BI)I
    .registers 3

    .line 5
    aget-byte v0, p0, p1

    and-int/lit16 v0, v0, 0xff

    add-int/lit8 p1, p1, 0x1

    aget-byte p0, p0, p1

    and-int/lit16 p0, p0, 0xff

    shl-int/lit8 p0, p0, 0x8

    or-int/2addr p0, v0

    return p0
.end method

.method private static u32([BI)J
    .registers 9

    .line 6
    aget-byte v0, p0, p1

    int-to-long v0, v0

    const-wide/16 v2, 0xff

    and-long/2addr v0, v2

    add-int/lit8 v4, p1, 0x1

    aget-byte v4, p0, v4

    int-to-long v4, v4

    and-long/2addr v4, v2

    const/16 v6, 0x8

    shl-long/2addr v4, v6

    or-long/2addr v0, v4

    add-int/lit8 v4, p1, 0x2

    aget-byte v4, p0, v4

    int-to-long v4, v4

    and-long/2addr v4, v2

    const/16 v6, 0x10

    shl-long/2addr v4, v6

    or-long/2addr v0, v4

    add-int/lit8 p1, p1, 0x3

    aget-byte p0, p0, p1

    int-to-long p0, p0

    and-long/2addr p0, v2

    const/16 v2, 0x18

    shl-long/2addr p0, v2

    or-long/2addr p0, v0

    return-wide p0
.end method
