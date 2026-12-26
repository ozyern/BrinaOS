.class public final Lcom/oplus/ocs/camera/compat/Cam6Ratio;
.super Ljava/lang/Object;


# direct methods
.method public static fix(Ljava/util/List;Ljava/lang/String;)Ljava/util/List;
    .registers 8

    if-eqz p0, :cond_43

    const-string v0, "capture_yuv"

    invoke-virtual {v0, p1}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v0

    if-eqz v0, :cond_43

    new-instance v0, Ljava/util/ArrayList;

    invoke-direct {v0}, Ljava/util/ArrayList;-><init>()V

    invoke-interface {p0}, Ljava/util/List;->iterator()Ljava/util/Iterator;

    move-result-object v1

    :goto_13
    invoke-interface {v1}, Ljava/util/Iterator;->hasNext()Z

    move-result v2

    if-eqz v2, :cond_42

    invoke-interface {v1}, Ljava/util/Iterator;->next()Ljava/lang/Object;

    move-result-object v2

    instance-of v3, v2, Landroid/util/Size;

    if-eqz v3, :cond_3e

    move-object v3, v2

    check-cast v3, Landroid/util/Size;

    invoke-virtual {v3}, Landroid/util/Size;->getHeight()I

    move-result v4

    const/16 v5, 0x8ca

    if-ne v4, v5, :cond_2f

    const/16 v4, 0xbb8

    goto :goto_35

    :cond_2f
    const/16 v5, 0x72c

    if-ne v4, v5, :cond_3e

    const/16 v4, 0x990

    :goto_35
    new-instance v2, Landroid/util/Size;

    invoke-virtual {v3}, Landroid/util/Size;->getWidth()I

    move-result v3

    invoke-direct {v2, v3, v4}, Landroid/util/Size;-><init>(II)V

    :cond_3e
    invoke-virtual {v0, v2}, Ljava/util/ArrayList;->add(Ljava/lang/Object;)Z

    goto :goto_13

    :cond_42
    return-object v0

    :cond_43
    return-object p0
.end method
