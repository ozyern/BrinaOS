.class public Lcom/oplus/ocs/camera/producer/decision/Port8tRtbCap;
.super Ljava/lang/Object;


# direct methods
.method public static dropSlave(Lcom/oplus/ocs/camera/consumer/apsAdapter/adapter/ApsResult$ImageBuffer;Lcom/oplus/ocs/camera/common/util/CameraRequestTag;)Z
    .registers 12

    const/4 v0, 0x0

    if-nez p0, :cond_4

    return v0

    :cond_4
    if-eqz p1, :cond_10

    iget-object v1, p1, Lcom/oplus/ocs/camera/common/util/CameraRequestTag;->mCameraType:Ljava/lang/String;

    const-string v2, "rear_portrait"

    invoke-virtual {v2, v1}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v1

    if-nez v1, :cond_11

    :cond_10
    return v0

    :cond_11
    :try_start_11
    invoke-virtual {p0}, Lcom/oplus/ocs/camera/consumer/apsAdapter/adapter/ApsResult$ImageBuffer;->getImage()Landroid/media/Image;

    move-result-object v1

    if-eqz v1, :cond_88

    invoke-virtual {v1}, Landroid/media/Image;->getWidth()I

    move-result v2

    invoke-virtual {v1}, Landroid/media/Image;->getHeight()I

    move-result v3

    const/4 v4, 0x0

    const/high16 v5, 0x3f800000    # 1.0f

    const/4 v6, -0x1

    if-eqz p1, :cond_2f

    iget v5, p1, Lcom/oplus/ocs/camera/common/util/CameraRequestTag;->mZoomValue:F

    iget v7, p1, Lcom/oplus/ocs/camera/common/util/CameraRequestTag;->mZoomDisplayRatio:F

    invoke-static {v5, v7}, Ljava/lang/Math;->max(FF)F

    move-result v5

    iget v6, p1, Lcom/oplus/ocs/camera/common/util/CameraRequestTag;->mMasterPipeline:I

    :cond_2f
    const/16 v7, 0xc80

    if-eq v2, v7, :cond_4a

    const/16 v7, 0xaf0

    if-eq v2, v7, :cond_4a

    const/high16 v7, 0x3fc00000    # 1.5f

    cmpl-float v7, v5, v7

    if-gez v7, :cond_42

    const/16 v7, 0x1040

    if-ne v2, v7, :cond_4b

    goto :goto_4a

    :cond_42
    const/16 v7, 0xfa0

    if-ne v2, v7, :cond_4b

    const/16 v7, 0xbb8

    if-ne v3, v7, :cond_4b

    :cond_4a
    :goto_4a
    const/4 v4, 0x0

    :cond_4b
    new-instance v7, Ljava/lang/StringBuilder;

    invoke-direct {v7}, Ljava/lang/StringBuilder;-><init>()V

    const-string v8, "size="

    invoke-virtual {v7, v8}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    invoke-virtual {v7, v2}, Ljava/lang/StringBuilder;->append(I)Ljava/lang/StringBuilder;

    const-string v8, "x"

    invoke-virtual {v7, v8}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    invoke-virtual {v7, v3}, Ljava/lang/StringBuilder;->append(I)Ljava/lang/StringBuilder;

    const-string v8, " zoom="

    invoke-virtual {v7, v8}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    invoke-virtual {v7, v5}, Ljava/lang/StringBuilder;->append(F)Ljava/lang/StringBuilder;

    const-string v8, " master="

    invoke-virtual {v7, v8}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    invoke-virtual {v7, v6}, Ljava/lang/StringBuilder;->append(I)Ljava/lang/StringBuilder;

    const-string v8, " drop="

    invoke-virtual {v7, v8}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    invoke-virtual {v7, v4}, Ljava/lang/StringBuilder;->append(Z)Ljava/lang/StringBuilder;

    invoke-virtual {v7}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v7

    const-string v8, "Cam6PortraitGate"

    invoke-static {v8, v7}, Landroid/util/Log;->i(Ljava/lang/String;Ljava/lang/String;)I

    if-eqz v4, :cond_88

    invoke-virtual {p0}, Lcom/oplus/ocs/camera/consumer/apsAdapter/adapter/ApsResult$ImageBuffer;->close()V
    :try_end_86
    .catch Ljava/lang/Throwable; {:try_start_11 .. :try_end_86} :catch_88

    const/4 v0, 0x1

    return v0

    :catch_88
    :cond_88
    const/4 v0, 0x0

    return v0
.end method

.method public static role(Lcom/oplus/ocs/camera/consumer/apsAdapter/adapter/ApsResult$ImageBuffer;IILcom/oplus/ocs/camera/common/util/CameraRequestTag;)I
    .registers 12

    move v0, p1

    if-eqz p0, :cond_6d

    if-eqz p3, :cond_6d

    :try_start_5
    iget-object v1, p3, Lcom/oplus/ocs/camera/common/util/CameraRequestTag;->mCameraType:Ljava/lang/String;

    const-string v2, "rear_portrait"

    invoke-virtual {v2, v1}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v1

    if-eqz v1, :cond_6d

    invoke-virtual {p0}, Lcom/oplus/ocs/camera/consumer/apsAdapter/adapter/ApsResult$ImageBuffer;->getImage()Landroid/media/Image;

    move-result-object v1

    if-eqz v1, :cond_6d

    invoke-virtual {v1}, Landroid/media/Image;->getWidth()I

    move-result v2

    iget v3, p3, Lcom/oplus/ocs/camera/common/util/CameraRequestTag;->mZoomValue:F

    iget v4, p3, Lcom/oplus/ocs/camera/common/util/CameraRequestTag;->mZoomDisplayRatio:F

    invoke-static {v3, v4}, Ljava/lang/Math;->max(FF)F

    move-result v3

    const/high16 v4, 0x3fc00000    # 1.5f

    cmpl-float v4, v3, v4

    if-ltz v4, :cond_37

    const/16 v4, 0x1040

    if-ne v2, v4, :cond_30

    const/4 v4, 0x3

    if-ne p1, v4, :cond_37

    const/4 v0, 0x0

    goto :goto_37

    :cond_30
    const/16 v4, 0xfa0

    if-ne v2, v4, :cond_37

    if-nez p1, :cond_37

    const/4 v0, 0x3

    :cond_37
    :goto_37
    new-instance v5, Ljava/lang/StringBuilder;

    invoke-direct {v5}, Ljava/lang/StringBuilder;-><init>()V

    const-string v6, "width="

    invoke-virtual {v5, v6}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    invoke-virtual {v5, v2}, Ljava/lang/StringBuilder;->append(I)Ljava/lang/StringBuilder;

    const-string v6, " role="

    invoke-virtual {v5, v6}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    invoke-virtual {v5, p1}, Ljava/lang/StringBuilder;->append(I)Ljava/lang/StringBuilder;

    const-string v6, "->"

    invoke-virtual {v5, v6}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    invoke-virtual {v5, v0}, Ljava/lang/StringBuilder;->append(I)Ljava/lang/StringBuilder;

    const-string v6, " phys="

    invoke-virtual {v5, v6}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    invoke-virtual {v5, p2}, Ljava/lang/StringBuilder;->append(I)Ljava/lang/StringBuilder;

    const-string v6, " zoom="

    invoke-virtual {v5, v6}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    invoke-virtual {v5, v3}, Ljava/lang/StringBuilder;->append(F)Ljava/lang/StringBuilder;

    invoke-virtual {v5}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v5

    const-string v6, "Cam6PortraitRole"

    invoke-static {v6, v5}, Landroid/util/Log;->i(Ljava/lang/String;Ljava/lang/String;)I
    :try_end_6d
    .catch Ljava/lang/Throwable; {:try_start_5 .. :try_end_6d} :catch_6e

    :cond_6d
    return v0

    :catch_6e
    return p1
.end method
