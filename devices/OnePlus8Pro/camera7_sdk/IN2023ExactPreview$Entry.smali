.class Lcom/oplus/ocs/camera/compat/IN2023ExactPreview$Entry;
.super Ljava/lang/Object;
.source "IN2023ExactPreview.java"


# annotations
.annotation system Ldalvik/annotation/EnclosingClass;
    value = Lcom/oplus/ocs/camera/compat/IN2023ExactPreview;
.end annotation

.annotation system Ldalvik/annotation/InnerClass;
    accessFlags = 0xa
    name = "Entry"
.end annotation


# instance fields
.field handle:Ljava/lang/Object;

.field plus:Ljava/lang/Object;

.field recorded:J


# direct methods
.method constructor <init>(Ljava/lang/Object;Ljava/lang/Object;J)V
    .registers 5

    .line 7
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    iput-object p1, p0, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview$Entry;->plus:Ljava/lang/Object;

    iput-object p2, p0, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview$Entry;->handle:Ljava/lang/Object;

    iput-wide p3, p0, Lcom/oplus/ocs/camera/compat/IN2023ExactPreview$Entry;->recorded:J

    return-void
.end method
