#!/usr/bin/env python3
"""Move the OnePlus 8 Pro (IN2023) sensor hooks into a Camera 7.0 unit SDK.

usage: patch_camera7_op8pro.py <disassembled SDK dir> <hook dir>
       patch_camera7_op8pro.py --config <odm/etc/camera/config dir>

The hooks come from a working ColorOS 17 port that runs Camera 6.0. Every
anchor has to match exactly once; otherwise nothing is written and the exit
code is 1, so an SDK with a different layout is never half patched.
"""
import json
import os
import re
import shutil
import sys

SDK = "com/oplus/ocs/camera/"
HOOK = "Lcom/oplus/ocs/camera/compat/"
OBJ = "Ljava/lang/Object;"
files = {}


def load(root, name):
    path = os.path.join(root, SDK, name + ".smali")
    if path not in files:
        with open(path, encoding="utf-8") as f:
            files[path] = f.read()
    return path


def method(root, name, sig, change):
    """Run change() on the body of the one method whose name+signature starts with sig."""
    path = load(root, name)
    found = list(re.finditer(r"^\.method (?![^\n]*\bnative\b)[^\n]*" + re.escape(" " + sig) +
                             r".*?^\.end method\n", files[path], re.M | re.S))
    if len(found) != 1:
        raise ValueError(f"{name} {sig}: {len(found)} methods")
    old = found[0].group(0)
    new = change(old)
    if new == old:
        raise ValueError(f"{name} {sig}: anchor not found")
    files[path] = files[path][:found[0].start()] + new + files[path][found[0].end():]


def once(pattern, repl):
    def change(body):
        new, n = re.subn(pattern, lambda m: m.expand(repl), body, flags=re.M)
        if n != 1:
            raise ValueError(f"{n} matches for {pattern[:70]}")
        return new
    return change


def prologue(code, registers=None):
    """Insert code before the first instruction, after .registers and annotations."""
    def change(body):
        lines = body.split("\n")
        i = next(k for k, l in enumerate(lines) if l.strip().startswith(".registers"))
        if registers:
            lines[i] = f"    .registers {max(registers, int(lines[i].split()[1]))}"
        i += 1
        while i < len(lines):
            l = lines[i].strip()
            if l.startswith(".param"):
                # A .param block only has an .end when annotations follow it.
                nxt = next((x.strip() for x in lines[i + 1:] if x.strip()), "")
                if nxt.startswith(".annotation"):
                    while lines[i].strip() != ".end param":
                        i += 1
            elif l.startswith(".annotation"):
                while lines[i].strip() != ".end annotation":
                    i += 1
            elif l:
                break
            i += 1
        return "\n".join(lines[:i] + code.strip("\n").split("\n") + [""] + lines[i:])
    return change


def wrap(root, hooks, name, **renames):
    """Rename the SDK's own methods and add the ones that call them."""
    path = load(root, name)
    for old, new in renames.items():
        files[path], n = re.subn(r"^(\.method [^\n]* )" + old + r"\(", r"\g<1>" + new + "(", files[path], flags=re.M)
        if n != 1:
            raise ValueError(f"{name} {old}: {n} methods")
    with open(os.path.join(hooks, name.split("/")[-1] + ".methods"), encoding="utf-8") as f:
        added = f.read()
    for new in re.findall(r"^\.method [^\n]* (\S+)$", added, re.M):
        if re.search(r"^\.method [^\n]* " + re.escape(new) + "$", files[path], re.M):
            raise ValueError(f"{name}: already has {new}")
    files[path] += "\n" + added


def portrait(root, hooks):
    """Rear portrait as one fused stream (rear_portrait), front portrait streams."""
    port = "Lcom/oplus/ocs/camera/producer/decision/Port8tHfr;->"
    cap = "Lcom/oplus/ocs/camera/producer/decision/Port8tRtbCap;->"
    strip = ("Lcom/oplus/ocs/camera/consumer/apsAdapter/config/Port8tBokeh;->"
             "strip([Ljava/lang/String;)[Ljava/lang/String;")
    tag = "Lcom/oplus/ocs/camera/common/util/CameraRequestTag;"
    buf = "Lcom/oplus/ocs/camera/consumer/apsAdapter/adapter/ApsResult$ImageBuffer;"
    base = "producer/mode/BaseMode"

    # Session codes of the 8 Pro HAL; the APS gets 0 for its fused stream.
    method(root, base, "configure(Lcom/oplus/ocs/camera/common/parameter/SdkCameraDeviceConfig;", once(
        r"^(    invoke-virtual \{v0\}, [^\n]*CameraSessionEntity;->getOperationMode\(\)I\n\s+move-result v2\n)"
        r"(?=\s+iput v2, v1, [^\n]*ApsRequestTag;->mOperationMode:I)", f"""\
    const-string v2, "rear_portrait"

    invoke-virtual {{v2, p2}}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v2

    if-eqz v2, :in2023_front

    const-string v2, "a00a"

    goto :in2023_set

    :in2023_front
    const-string v2, "front_main"

    invoke-virtual {{v2, p2}}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v2

    if-eqz v2, :in2023_go

    instance-of v2, p0, Lcom/oplus/ocs/camera/producer/mode/PortraitMode;

    if-eqz v2, :in2023_fast

    const-string v2, "0000"

    goto :in2023_set

    :in2023_fast
    instance-of v2, p0, Lcom/oplus/ocs/camera/producer/mode/FastVideoMode;

    if-eqz v2, :in2023_go

    const-string v2, "f00c"

    :in2023_set
    invoke-virtual {{v0, v2}}, Lcom/oplus/ocs/camera/producer/device/CameraSessionEntity;->setOperationMode(Ljava/lang/String;)V

    :in2023_go
\\1
    invoke-static {{v2}}, {port}apsOp(I)I

    move-result v2
"""))
    method(root, base, "buildStreamSurface(", prologue(f"""
    move-object/from16 v0, p0

    invoke-static {{v0}}, {port}mark({OBJ})V
"""))
    method(root, base, "buildStreamSurface(", once(
        r"(Cam6Ratio;->fix\([^\n]*\n\s+move-result-object v0\n)", r"\1" + f"""
    move-object/from16 v1, p2

    invoke-static {{v0, v8, v1, v7}}, {port}size(Ljava/util/List;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;)Ljava/util/List;

    move-result-object v0
"""))
    fused = f"""
    invoke-static {{}}, {port}isRtbPreview()Z

    move-result v0

    if-eqz v0, :in2023_go

    const/4 v0, 0x1

    return v0

    :in2023_go
"""
    method(root, base, "checkPreviewResult(", prologue(fused))
    method(root, "producer/mode/PortraitMode", "getCaptureStreamNum(", prologue(fused, registers=3))
    method(root, "producer/mode/PortraitMode", "getPreviewStreamNum(", prologue(fused, registers=4))
    with open(os.path.join(hooks, "PortraitMode.front"), encoding="utf-8") as f:
        front = f.read()
    method(root, "producer/mode/PortraitMode", "updateStageParameterBuilder(", once(
        r"^(    invoke-super [^\n]*->updateStageParameterBuilder\([^\n]*\n)", r"\1\n" + front.replace("\\", r"\\")))
    wrap(root, hooks, "producer/mode/PortraitMode")

    def algo_flags(body):
        new, n = re.subn(r"(    iput-object v5, v8, [^\n]*CameraRequestTag;->mApsAlgoFlags:\[Ljava/lang/String;\n)",
                         lambda m: f"    invoke-static {{v5}}, {strip}\n\n    move-result-object v5\n\n" + m.group(1), body)
        if n != 2:
            raise ValueError(f"{n} matches for mApsAlgoFlags")
        return new
    method(root, base, "createRequestTag(", algo_flags)

    # Stream buffers: the fused preview is private and goes straight to the screen.
    method(root, "common/surface/SurfacePool", "createImageReader(", once(
        r"(SurfaceWrapper;->getFormat\(\)I\n\s+move-result v3\n)(?=\s+invoke-virtual \{v0, v3\}, [^\n]*setDefaultHardwareBufferFormat)",
        r"\1" + f"\n    invoke-static {{p1, v3}}, {port}readerFormat({OBJ}I)I\n\n    move-result v3\n"))
    method(root, "common/surface/SurfacePool", "createImageReader(", once(
        r"(Size;->getHeight\(\)I\n\s+move-result v5\n)(?=\s+if-eq v0, v5, )",
        r"\1" + f"\n    invoke-static {{p1, v5}}, {port}readerFormat({OBJ}I)I\n\n    move-result v5\n"))
    method(root, "producer/decision/SurfaceDecision",
           "createReaderSurface(ILjava/lang/String;Ljava/lang/String;Landroid/util/Size;Landroid/util/Size;IIILjava/lang/Long;",
           prologue(f"""
    move-object/from16 v0, p2

    move-object/from16 v2, p3

    move-object/from16 v1, p10

    invoke-static {{v0, v2, v1}}, {port}usage(Ljava/lang/String;Ljava/lang/String;Ljava/lang/Long;)Ljava/lang/Long;

    move-result-object v1

    move-object/from16 p10, v1
"""))
    method(root, "producer/device/Camera2Impl", "findWrapper(Ljava/lang/String;Ljava/lang/String;ILandroid/util/Size;)", once(
        r"(->isSupportTuningRawSurfaceDecision\(\)Z\n\s+move-result v4\n)", r"\1" + f"""
    invoke-static {{}}, {port}isRtbPreview()Z

    move-result v3

    or-int/2addr v4, v3

    const/4 v3, 0x0
"""))
    method(root, "consumer/ConsumerImpl", "onPreviewFrameImageArrived(", once(
        r"(iget-boolean v1, v1, [^\n]*->mbSupportVideoAsdProcessInAps:Z\n)", r"\1" + f"""
    invoke-static {{}}, {port}isRtbPreview()Z

    move-result v2

    or-int/2addr v1, v2
"""))
    method(root, "consumer/ConsumerImpl", "onPreviewReceived(", prologue(f"""
    invoke-static {{}}, {port}isRtbPreview()Z

    move-result v0

    if-eqz v0, :in2023_go

    move-object/from16 v0, p1

    if-eqz v0, :in2023_go

    invoke-virtual {{v0}}, Lcom/oplus/ocs/camera/consumer/apsAdapter/adapter/ApsResult;->port8tDropImage()V

    :in2023_go
"""))
    wrap(root, hooks, "consumer/apsAdapter/adapter/ApsResult")
    method(root, "consumer/ApsProcessor", "generateImageInfo(", once(
        r'(const-string v2, "surface_key_preview_frame"\n(?:(?!const-string)[^\n]*\n){0,10}?\s+if-eqz v2, (:cond_\w+)\n)(?=\s+const/16 v1, 0x13\n)',
        r"\1" + f"\n    invoke-static {{}}, {port}isRtbPreview()Z\n\n    move-result v2\n\n    if-nez v2, \\2\n"))
    method(root, "consumer/ApsProcessor", f"addPictureImage({buf}", prologue(f"""
    invoke-static {{p1, p5}}, {cap}dropSlave({buf}{tag})Z

    move-result v0

    if-eqz v0, :in2023_go

    return-void

    :in2023_go
    invoke-static {{p1, p2, p3, p5}}, {cap}role({buf}II{tag})I

    move-result p2
"""))
    for sig, key in (("get(Lcom/oplus/ocs/camera/common/parameter/apsadapter/ApsBaseParameter$Key;)", "v0"),
                     ("get(Ljava/lang/String;Ljava/lang/Class;", "p1")):
        method(root, "appinterface/CameraPreviewCallbackAdapter$PreviewResult", sig, once(
            r"^(    return-object p0\n)",
            f"    invoke-static {{{key}, p0}}, {port}fixCamId(Ljava/lang/String;{OBJ}){OBJ}\n\n    move-result-object p0\n\n" + r"\1"))


def professional(root, hooks):
    """Pro and Master mode: 48 MP pictures and the histogram stream the HAL insists on."""
    name = "producer/mode/ProfessionalMode"
    path = load(root, name)
    files[path], n = re.subn(r"^# direct methods\n", """\
.field public static volatile cam6AppHiRes:Z

.field public static volatile cam6JpgMax:Z


# direct methods
""", files[path], flags=re.M)
    if n != 1:
        raise ValueError(f"{name}: {n} direct method sections")
    for target, value in (("needAddToTarget(", 1), ("needRemoveTarget(", 0)):
        method(root, name, target, prologue(f"""
    move-object/from16 v0, p2

    move-object/from16 v1, p3

    invoke-static {{v0, v1}}, Lcom/oplus/ocs/camera/producer/mode/ProfessionalMode;->in2023HistTarget(Ljava/lang/String;Lcom/oplus/ocs/camera/common/surface/SurfaceKey;)Z

    move-result v0

    if-eqz v0, :in2023_go

    const/4 v0, 0x{value}

    return v0

    :in2023_go
"""))
    wrap(root, hooks, name, getSurfaceFormatBySurfaceType="cam6OrigSurfaceFormat",
         getSurfaceSize="cam6OrigGetSurfaceSize", getSurfaceUseCase="cam6OrigGetSurfaceUseCase")


def movie(root, hooks):
    """Movie mode: session codes per lens, and manual white balance in Kelvin."""
    name = "producer/mode/MovieMode"
    wb = ("Lcom/oplus/ocs/camera/producer/mode/MovieMode;->"
          "setIn2023MovieWb(Lcom/oplus/ocs/camera/metadata/parameter/PreviewParameter$Builder;I)V")
    method(root, name, "checkColorTemperature(", once(
        r"(if-eq v0, p0, (:cond_\w+)\n)((?:(?!^    :cond_)[^\n]*\n)*)^    \2\n",
        r"\1" + f"\n    invoke-static {{p1, p0}}, {wb}\n" + r"\3    \2" + f"""
    const/4 p0, -0x1

    invoke-static {{p1, p0}}, {wb}
"""))
    method(root, name, "onConfigure(", once(
        r"^(    invoke-super [^\n]*VideoMode;->onConfigure\([^\n]*\n)", r"\1" + """
    const-string v0, "rear_wide"

    invoke-virtual {v0, p3}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v0

    if-nez v0, :in2023_direct

    const-string v0, "rear_tele"

    invoke-virtual {v0, p3}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v0

    if-eqz v0, :in2023_mode

    :in2023_direct
    const/4 v0, 0x0

    iput-boolean v0, p4, Lcom/oplus/ocs/camera/common/util/ApsRequestTag;->mbPreviewProcessByAps:Z

    :in2023_mode
    invoke-virtual {p0, p3}, Lcom/oplus/ocs/camera/producer/mode/MovieMode;->getConfigureParameter(Ljava/lang/String;)Lcom/oplus/ocs/camera/metadata/parameter/Parameter;

    move-result-object v0

    if-eqz v0, :in2023_go

    sget-object v1, Lcom/oplus/ocs/camera/metadata/UConfigureKeys;->KEY_MOVIE_HDR_ENABLE:Lcom/oplus/ocs/camera/metadata/ConfigureKey;

    invoke-virtual {v0, v1}, Lcom/oplus/ocs/camera/metadata/parameter/Parameter;->get(Lcom/oplus/ocs/camera/metadata/RequestKey;)Ljava/lang/Object;

    move-result-object v0

    sget-object v1, Lcom/oplus/ocs/camera/common/util/CameraConstant;->STATUS_ON:Ljava/lang/Byte;

    invoke-virtual {v1, v0}, Ljava/lang/Byte;->equals(Ljava/lang/Object;)Z

    move-result v0

    if-eqz v0, :in2023_eis

    const-string v0, "F01E"

    goto :in2023_set

    :in2023_eis
    invoke-virtual {p1}, Lcom/oplus/ocs/camera/producer/device/CameraSessionEntity;->getOperationMode()I

    move-result v0

    const v1, 0x80a4

    if-ne v0, v1, :in2023_go

    const-string v0, "rear_main"

    invoke-virtual {v0, p3}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v0

    if-nez v0, :in2023_go

    const-string v0, "F01C"

    :in2023_set
    invoke-virtual {p1, v0}, Lcom/oplus/ocs/camera/producer/device/CameraSessionEntity;->setOperationMode(Ljava/lang/String;)V

    :in2023_go
"""))
    wrap(root, hooks, name)


def config(folder):
    """Turn on Master mode and XPAN in the odm camera configs."""
    # The HAL has no 8000x3636 or 8192x3724 stream; 8000x3600 holds the XPAN crop.
    size = "8000x3600"
    tags = (("com.oplus.feature.master.mode.support", "Float", "1", "1"),
            ("com.oplus.feature.master.mode.version", "Float", "1", "2.0"),
            ("com.oplus.feature.xpan.mode.support", "Byte", "1", "1"),
            ("com.oplus.xpan.mode.version", "Int32", "1", "3"),
            ("com.oplus.xpan.main.picturesize", "Int32", "2", size),
            ("com.oplus.xpan.wide.picturesize", "Int32", "2", size))
    out = {}
    path = os.path.join(folder, "oplus_camera_config")
    with open(path, encoding="utf-8") as f:
        features = json.load(f)
    for tag, kind, count, value in tags:
        features = [e for e in features if e.get("VendorTag") != tag]
        features.append({"VendorTag": tag, "Type": kind, "Count": count, "Value": value})
    out[path] = features

    path = os.path.join(folder, "camera_unit_config")
    with open(path, encoding="utf-8") as f:
        unit = json.load(f)
    for camera in ("rear_main", "rear_wide"):
        if "xpan_mode" not in unit["mode_type_list"][camera]:
            unit["mode_type_list"][camera].append("xpan_mode")
        unit["vendor_tag_type_values"][f"com.oplus.xpan.{camera[5:]}.picturesize"] = size
    # Same session as 48 MP photos; the HAL does not know 80AC.
    unit["mode_operation_mode"]["xpan_mode"] = unit["mode_operation_mode"]["high_pixel_mode"]
    unit["usecase_info"]["xpan_case"] = unit["usecase_info"]["ai_high_pixel_case"]
    out[path] = unit
    for path, data in out.items():
        with open(path, "w", encoding="utf-8") as f:
            json.dump(data, f, indent=2, ensure_ascii=False)
    print("Master mode and XPAN turned on in the camera configs")


def main(root, hooks):
    call = f"invoke-static {{%s}}, {HOOK}"

    # Raw photos: black level of the 8 Pro sensors.
    method(root, "common/util/Util", "buildRawImage(", once(
        r"(ByteArrayOutputStream;->toByteArray\(\)\[B\n\s+move-result-object v6\n)",
        r"\1" + f"""
    move-object/from16 v5, p0

    iget-object v5, v5, Lcom/oplus/ocs/camera/common/util/CameraRequestTag;->mCameraType:Ljava/lang/String;

    invoke-static {{v6, v5}}, {HOOK}IN2023DngBlackLevel;->fix([BLjava/lang/String;)[B

    move-result-object v6
"""))
    method(root, "common/util/Util", "getCropRegionForZoom(Ljava/lang/Float;Ljava/lang/String;)", prologue(f"""
    invoke-static/range {{p0 .. p1}}, {HOOK}IN2023ZoomMinimum;->clamp(Ljava/lang/Float;Ljava/lang/String;)Ljava/lang/Float;

    move-result-object p0
"""))

    # Preview results.
    method(root, "consumer/ApsProcessor$ApsServiceListener", "onPreviewReceived(", prologue(f"""
    invoke-static/range {{p1 .. p2}}, {HOOK}IN2023ExactPreview;->attach({OBJ}{OBJ})V
"""))
    method(root, "consumer/ConsumerImpl",
           "onPreviewMetaArrived(Landroid/hardware/camera2/CaptureRequest;Lcom/oplus/hardware/camera2/OplusCaptureResult;",
           prologue(f"""
    invoke-static {{p2}}, {HOOK}IN2023ExactPreview;->record({OBJ})V

    invoke-static {{p1, p2}}, {HOOK}Cam6Hdr;->inject({OBJ}{OBJ})V
"""))
    method(root, "consumer/ConsumerImpl", "onDecisionArrived(", prologue(f"""
    iget-object v0, p0, Lcom/oplus/ocs/camera/consumer/ConsumerImpl;->mApsTag:Lcom/oplus/ocs/camera/common/util/ApsRequestTag;

    invoke-static {{v0, p1}}, {HOOK}Cam6Macro;->onResult({OBJ}{OBJ})V

    invoke-static {{p1, p2}}, {HOOK}IN2023Routing;->adapt({OBJ}{OBJ})V

    invoke-static {{p0, p2}}, {HOOK}IN2023FreshDecision;->preserve({OBJ}{OBJ})Z

    move-result p1

    if-eqz p1, :in2023_go

    return-void

    :in2023_go
""", registers=4))
    method(root, "consumer/apsAdapter/APSClient",
           "previewDecision(Lcom/oplus/ocs/camera/consumer/apsAdapter/adapter/ApsPreviewDecisionParam;", once(
               r"^    return-object v1\n(?=\.end method)",
               f"    invoke-static {{v1}}, {HOOK}Cam6Hdr;->force({OBJ})V\n\n    return-object v1\n"))
    method(root, "consumer/ApsProcessor", "getAlgoFromApp(", once(
        r"(iget-boolean v2, p1, [^\n]*;->mbFaceRectifyOpen:Z\n\s+if-eqz v2, (:cond_\w+)\n)",
        r"\1" + f"""
    invoke-static {{p1}}, {HOOK}Cam6Hdr;->isFront({OBJ})Z

    move-result v2

    if-nez v2, \\2
"""))

    # Metadata names that the 8 Pro camera HAL uses.
    method(root, "consumer/apsAdapter/adapter/ApsTotalResult$CaptureResultWrapper",
           "get(Landroid/hardware/camera2/CaptureResult$Key;)", once(
               r"invoke-virtual \{v0, p1\}, Landroid/hardware/camera2/CaptureResult;->get\([^\n]*",
               f"invoke-static {{v0, p1}}, {HOOK}IN2023CaptureMetadata;->get({OBJ}{OBJ}){OBJ}"))
    method(root, "metadata/captureresult/OplusCaptureResultImpl",
           "get(Landroid/hardware/camera2/CaptureResult$Key;)", once(
               r"invoke-virtual \{p0, p1\}, Landroid/hardware/camera2/CaptureResult;->get\([^\n]*",
               f"invoke-static {{p0, p1}}, {HOOK}IN2023LuxMetadata;->get({OBJ}{OBJ}){OBJ}"))
    method(root, "producer/info/CameraCharacteristicsWrapper", "getVendorTagAndId(", lambda body: f"""\
.method public getVendorTagAndId()[Ljava/lang/String;
    .registers 3

    iget-object v0, p0, Lcom/oplus/ocs/camera/producer/info/CameraCharacteristicsWrapper;->mCameraCharacteristics:Landroid/hardware/camera2/CameraCharacteristics;

    iget-object v1, p0, Lcom/oplus/ocs/camera/producer/info/CameraCharacteristicsWrapper;->mVendorTagAndIdMap:Ljava/util/concurrent/ConcurrentHashMap;

    invoke-static {{v0, v1}}, {HOOK}IN2023VendorTags;->enumerate({OBJ}Ljava/util/Map;)[Ljava/lang/String;

    move-result-object v0

    return-object v0
.end method
""")

    # Requests and sessions.
    method(root, "metadata/parameter/CaptureRequestBuilderProxy", "build(", prologue(f"""
    invoke-static/range {{p0 .. p0}}, {HOOK}IN2023ZoomScale;->prepare({OBJ})V

    iget-object v0, p0, Lcom/oplus/ocs/camera/metadata/parameter/CaptureRequestBuilderProxy;->mBuilder:Landroid/hardware/camera2/CaptureRequest$Builder;

    invoke-static {{v0}}, {HOOK}Cam6Macro;->apply({OBJ})V

    invoke-static {{v0}}, {HOOK}Cam6Hdr;->noBeauty({OBJ})V
"""))
    method(root, "producer/device/CameraSessionEntity", "getOperationMode(", prologue(f"""
    invoke-static {{p0}}, {HOOK}IN2023FrontSession;->normalPhoto({OBJ})I

    move-result v0

    if-ltz v0, :in2023_go

    return v0

    :in2023_go
"""))
    method(root, "producer/mode/BaseMode", "needAddToTarget(", prologue(f"""
    move-object/from16 v0, p2

    move-object/from16 v1, p3

    move-object/from16 v2, p5

    invoke-static {{v0, v1, v2}}, {HOOK}IN2023CaptureTargets;->required(Ljava/lang/String;{OBJ}{OBJ})Z

    move-result v0

    if-eqz v0, :in2023_go

    return v0

    :in2023_go
"""))
    method(root, "producer/mode/BaseMode", "buildStreamSurface(", once(
        r"(invoke-virtual/range \{v0 \.\. v5\}, [^\n]*BaseMode;->getSurfaceSize\([^\n]*\n\s+move-result-object v0\n)",
        r"\1" + f"""
    invoke-static {{v0, v8}}, {HOOK}Cam6Ratio;->fix(Ljava/util/List;Ljava/lang/String;)Ljava/util/List;

    move-result-object v0
"""))

    # Front photos: full picture size, and a stream setup the HAL accepts.
    wrap(root, hooks, "producer/mode/PhotoMode", getSurfaceSize="cam6OrigSurfaceSize",
         getSurfaceUseCase="cam6OrigSurfaceUseCase", onConfigure="cam6OrigOnConfigure")
    portrait(root, hooks)
    # 48 MP: the HAL gives YUV for full size pictures, not HEIC.
    wrap(root, hooks, "producer/mode/HighPixelMode", getSurfaceFormatBySurfaceType="cam6OrigSurfaceFormat")
    professional(root, hooks)
    movie(root, hooks)
    # XPAN is one more full size photo for the HAL.
    wrap(root, hooks, "producer/mode/XpanMode", getSurfaceFormatBySurfaceType="cam6OrigSurfaceFormat")

    for path, text in files.items():
        with open(path, "w", encoding="utf-8") as f:
            f.write(text)
    for name in os.listdir(hooks):
        if name.endswith(".smali"):
            with open(os.path.join(hooks, name), encoding="utf-8") as f:
                cls = re.search(r"^\.class .*L([^;]+);", f.readline()).group(1)
            os.makedirs(os.path.dirname(os.path.join(root, cls)), exist_ok=True)
            shutil.copy(os.path.join(hooks, name), os.path.join(root, cls + ".smali"))
    print(f"{len(files)} SDK classes patched")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    try:
        config(sys.argv[2]) if sys.argv[1] == "--config" else main(*sys.argv[1:])
    except (OSError, ValueError, KeyError, StopIteration, AttributeError) as e:
        sys.exit(f"Camera 7.0 not patched: {e}")
