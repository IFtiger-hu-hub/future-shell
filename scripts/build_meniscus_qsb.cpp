#include <QCoreApplication>
#include <QFile>
#include <QFileInfo>
#include <QDir>
#include <QDebug>
#include <rhi/qshader.h>
#include <rhi/qshaderdescription.h>
#include <private/qshader_p.h>
#include <private/qshaderdescription_p.h>
#include <dlfcn.h>
#include <cstring>

typedef struct shaderc_compiler* shaderc_compiler_t;
typedef struct shaderc_compilation_result* shaderc_compilation_result_t;

// Uniform layout (240 bytes, 100% std140 aligned):
//   uK           : kBody (meniscus fillet radius onto popup card)
//   uRecoil      : parent bar surface-tension capillary wave amplitude in px (-4..+8)
//   uContentAlpha: inner UI opacity (0..1)
//   uBoxRect     : (boxX, boxY, boxW, boxH)
//   uBodyRect    : (bodyCx, bodyCy, bodyHalfW, bodyHalfH)
//   uBarRect     : (barCx, barCy, barHalfW, barHalfH)
//   uSocketRect  : (panelTeardropPx, barFillR, barFillG, barFillB)
//   uRadii       : (bodyRadius, barRadius, rNeck, edgeCode)  <-- signed rNeck: >0 attached, 0->-5 Rayleigh-Plateau pinch-off!
//   uExtra       : (rimCoord, ancBarAlong, ancPanelAlong, isGlass)
//   uFillColor   : popup fill RGBA
//   uBorderColor : rim border RGBA
//   uShadowColor : elevation shadow RGBA
//   uShadowParams: (shOffX, shOffY, shBlur, signedKBar)      <-- w > 0: hasContent=1, abs(w) = kBar

static const char *COMMON_BODY = R"(
float sdRoundBox(vec2 p, vec2 b, float r) {
    float rr = clamp(r, 0.0, min(b.x, b.y));
    vec2 q = abs(p) - b + vec2(rr);
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - rr;
}

float sdSegment(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / max(0.0001, dot(ba, ba)), 0.0, 1.0);
    return length(pa - ba * h);
}

// Inigo Quilez C2 cubic polynomial smooth-minimum: continuous slope & curvature everywhere
float sminCubic(float a, float b, float k) {
    if (k <= 0.001) return min(a, b);
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * h * k * (1.0 / 6.0);
}

// Evaluates unified fluid fission & coalescence SDF at host pixel coordinate p.
// Returns vec4(dScene, dBarRaw, frontCoord, dPopupOnly).
vec4 evalField(vec2 p) {
    float dBarRaw = sdRoundBox(p - ubuf.uBarRect.xy, ubuf.uBarRect.zw, ubuf.uRadii.y);
    float dBarMod = dBarRaw;
    float dBody = sdRoundBox(p - ubuf.uBodyRect.xy, ubuf.uBodyRect.zw, ubuf.uRadii.x);

    int edge = int(ubuf.uRadii.w + 0.5);
    vec2 outNormal = (edge == 0) ? vec2(1.0, 0.0)
                   : (edge == 1) ? vec2(-1.0, 0.0)
                   : (edge == 2) ? vec2(0.0, 1.0)
                                 : vec2(0.0, -1.0);
    float outSign = (edge == 0 || edge == 2) ? 1.0 : -1.0;
    float rim = ubuf.uExtra.x;
    float ancBar = ubuf.uExtra.y;
    float ancPanel = ubuf.uExtra.z;
    float frontCoord = (edge < 2) ? ((p.x - rim) * outNormal.x) : ((p.y - rim) * outNormal.y);
    float pAlong = (edge < 2) ? p.y : p.x;

    float barHalfThick = max(8.0, min(ubuf.uBarRect.z, ubuf.uBarRect.w));
    float barCenterAlong = (edge < 2) ? ubuf.uBarRect.y : ubuf.uBarRect.x;
    float barHalfSpan = (edge < 2) ? ubuf.uBarRect.w : ubuf.uBarRect.z;
    float barR = clamp(ubuf.uRadii.y, 0.0, barHalfThick);
    // Relaxed flatMargin so end icons (Launcher / Settings / Trash) retain full symmetric C2 coves
    float flatMargin = (barHalfSpan - barR * 0.70) - abs(pAlong - barCenterAlong);

    float bodyAcrossHalf = (edge < 2) ? ubuf.uBodyRect.z : ubuf.uBodyRect.w;
    float bodyCenterAcross = (edge < 2) ? ubuf.uBodyRect.x : ubuf.uBodyRect.y;
    float faceCoord = (edge == 1 || edge == 3)
        ? (bodyCenterAcross + bodyAcrossHalf)
        : (bodyCenterAcross - bodyAcrossHalf);
    float farCoord = (edge == 1 || edge == 3)
        ? (bodyCenterAcross - bodyAcrossHalf)
        : (bodyCenterAcross + bodyAcrossHalf);
    float gapNow = (faceCoord - rim) * outSign;
    float uFarNow = (farCoord - rim) * outSign;

    float rNeck = ubuf.uRadii.z;
    float kBody = ubuf.uK;
    float kBar = abs(ubuf.uShadowParams.w);
    float capGuard = smoothstep(-6.5, max(3.5, kBar * 0.36), flatMargin);

    // 1. Volume-conserving Ricker / capillary surface-tension ripple on parent bar rim
    float rec = ubuf.uRecoil;
    if (abs(rec) > 0.008) {
        float sigma = max(15.0, barHalfThick * 0.86);
        float dyNorm = (pAlong - ancBar) / sigma;
        float dy2 = dyNorm * dyNorm;
        float wavelet = (1.0 - 0.25 * dy2) * exp(-dy2) * capGuard;
        float barSideMask = smoothstep(-barHalfThick * 0.78, -0.5, frontCoord)
                          * (1.0 - smoothstep(12.0, 30.0, frontCoord));
        dBarMod -= rec * wavelet * barSideMask;
    }

    // 2. Capillary teardrop pull & damped snap-back wave on popup card's bar-facing wall
    float tear = ubuf.uSocketRect.x;
    if (abs(tear) > 0.008 && uFarNow > 2.0) {
        float intoPanel = (edge < 2) ? ((p.x - faceCoord) * outNormal.x) : ((p.y - faceCoord) * outNormal.y);
        float fadeInto = max(8.0, min(32.0, bodyAcrossHalf * 1.15));
        float panelFaceMask = 1.0 - smoothstep(2.0, fadeInto, intoPanel);
        float bodyStart = (edge < 2) ? (ubuf.uBodyRect.y - ubuf.uBodyRect.w) : (ubuf.uBodyRect.x - ubuf.uBodyRect.z);
        float bodyEnd   = (edge < 2) ? (ubuf.uBodyRect.y + ubuf.uBodyRect.w) : (ubuf.uBodyRect.x + ubuf.uBodyRect.z);
        float bodySpan  = max(4.0, bodyEnd - bodyStart);
        float sigmaP    = clamp(bodySpan * 0.22, 14.0, 38.0);
        float cornerPad = min(16.0, min(ubuf.uRadii.x * 0.72, bodySpan * 0.34));
        float cornerClear = smoothstep(bodyStart + 1.0, bodyStart + max(2.5, cornerPad), pAlong)
                          * smoothstep(bodyEnd - 1.0,   bodyEnd - max(2.5, cornerPad),   pAlong);
        float dpNorm = (pAlong - ancPanel) / sigmaP;
        float dp2 = dpNorm * dpNorm;
        float tearWave = (1.0 - 0.18 * dp2) * exp(-dp2) * cornerClear;
        dBody -= tear * tearWave * panelFaceMask;
    }

    // Once daughter droplet has fully retracted inside parent bar, render pure bar absorption ripple smoothly
    float bodyFade = smoothstep(-3.5, 3.5, uFarNow);
    if (bodyFade <= 0.001) {
        return vec4(dBarMod, dBarRaw, frontCoord, 10000.0);
    }

    // 3. Analytical Rayleigh-Plateau Catenoid Bridge & Pinch-Off Singularity:
    // As rNeck passes continuously from +12 -> 0 -> -5, sminCubic pinches to 0 at the gap midpoint
    // FIRST and retracts both conical meniscus tips smoothly back into bar and popup with zero pop!
    float bridgeAlpha = smoothstep(-5.0, 2.2, rNeck) * bodyFade;
    float dUnion;
    float dPopupOnly;
    if (bridgeAlpha > 0.001 && kBody > 0.1) {
        float rootInBar = min(barHalfThick * 0.55, 13.0);
        float rootInBody = min(bodyAcrossHalf * 0.62, 16.0);
        float aAcross = rim - outSign * rootInBar;
        float bOffset = clamp(gapNow + rootInBody, -rootInBar + 1.0, max(-rootInBar + 1.0, uFarNow - 3.0));
        float bAcross = rim + outSign * bOffset;

        vec2 ptA = (edge < 2) ? vec2(aAcross, ancBar) : vec2(ancBar, aAcross);
        vec2 ptB = (edge < 2) ? vec2(bAcross, ancPanel) : vec2(ancPanel, bAcross);
        float segDist = sdSegment(p, ptA, ptB);
        float effNeckR = mix(-5.0, rNeck, bodyFade);
        float dNeck = segDist - effNeckR;
        dNeck = max(dNeck, -frontCoord - barHalfThick * 0.72);

        float kBarEff = max(2.5, kBar * (0.35 + 0.65 * capGuard));
        float kMax = max(kBody, kBarEff);
        float neckZone = smoothstep(kMax * 1.25 + max(0.0, effNeckR), 0.0, segDist);
        float dBodies = sminCubic(dBarMod, dBody, (kBarEff * 0.88) * neckZone * bridgeAlpha);
        float kBlend = mix(kBarEff, kBody, smoothstep(0.0, max(4.0, gapNow), frontCoord)) * bridgeAlpha;
        dUnion = sminCubic(dBodies, dNeck, kBlend);

        float dNeckFront = max(dNeck, -frontCoord);
        dPopupOnly = sminCubic(dBody, dNeckFront, (kBody * 0.72) * bridgeAlpha);
    } else {
        dUnion = min(dBarMod, dBody);
        dPopupOnly = max(dBody, -frontCoord - 2.0);
    }

    return vec4(mix(dBarMod, dUnion, bodyFade), dBarRaw, frontCoord, mix(10000.0, dPopupOnly, bodyFade));
}

vec4 shadeMeniscus(vec2 uv, vec4 texSample) {
    vec2 p = ubuf.uBoxRect.xy + uv * ubuf.uBoxRect.zw;
    vec4 f = evalField(p);
    float d = f.x;
    float dBar = f.y;
    float front = f.z;

    float dX = evalField(p + vec2(0.5, 0.0)).x;
    float dY = evalField(p + vec2(0.0, 0.5)).x;
    float grad = max(0.42, 2.0 * length(vec2(dX - d, dY - d)));
    float dPx = d / grad;
    float aa = 0.72;
    float isGlass = ubuf.uExtra.w;

    int edge = int(ubuf.uRadii.w + 0.5);
    float pAlong = (edge < 2) ? p.y : p.x;
    float barHalfThick = max(8.0, min(ubuf.uBarRect.z, ubuf.uBarRect.w));
    float barCenterAlong = (edge < 2) ? ubuf.uBarRect.y : ubuf.uBarRect.x;
    float barHalfSpan = (edge < 2) ? ubuf.uBarRect.w : ubuf.uBarRect.z;
    float barR = clamp(ubuf.uRadii.y, 0.0, barHalfThick);
    float flatMargin = (barHalfSpan - barR * 0.70) - abs(pAlong - barCenterAlong);

    // Prevent any overlay fill/border from spilling into deep end-cap / inverted-flare spandrels
    float capFrontGuard = mix(smoothstep(-3.0, -1.2, front), 1.0, smoothstep(-8.5, -2.5, flatMargin));
    float frontSide = smoothstep(-barHalfThick - 2.0, -barHalfThick + 3.0, front) * capFrontGuard;
    float protrude = max(0.0, dBar - d);
    float engage = smoothstep(0.002, 0.12, protrude);
    float overlapDepth = mix(0.45, (isGlass > 0.5) ? -0.65 : -2.10, engage);
    float barMask = smoothstep(overlapDepth - aa, overlapDepth + aa, dBar) * frontSide;

    // Continuous analytical elevation shadow cast by popup card (+ protruding neck while attached)
    vec4 outPremul = vec4(0.0);
    float shBlur = ubuf.uShadowParams.z;
    if (shBlur > 0.5 && ubuf.uShadowColor.a > 0.002 && front > 0.2) {
        float dSh = evalField(p - ubuf.uShadowParams.xy).w;
        if (dSh < shBlur) {
            float shNorm = clamp(1.0 - dSh / shBlur, 0.0, 1.0);
            float shProfile = shNorm * shNorm * shNorm;
            // Clear parent bar smoothly; once detached (rNeck < -2), allow full floating card shadow!
            float detachedMix = 1.0 - smoothstep(-4.0, 0.5, ubuf.uRadii.z);
            float clearDist = mix(9.5, 4.5, detachedMix);
            float shBarClear = smoothstep(0.2, clearDist, dBar) * smoothstep(0.2, clearDist, front);
            float shOutside = smoothstep(-0.8, 0.9, dPx);
            float shA = ubuf.uShadowColor.a * shProfile * shBarClear * shOutside;
            outPremul = vec4(ubuf.uShadowColor.rgb * shA, shA);
        }
    }

    // Seamless Bar-to-Popup Liquid Surface Fill
    float fillCov = (1.0 - smoothstep(-aa, aa, dPx)) * barMask;
    if (fillCov > 0.0005) {
        float colorT = smoothstep(-1.0, (isGlass > 0.5) ? 15.0 : 11.0, front);
        vec3 surfRgb = mix(ubuf.uSocketRect.yzw, ubuf.uFillColor.rgb, colorT);
        float baseAlpha = ubuf.uFillColor.a;
        if (isGlass > 0.5) {
            float seamCover = engage * exp(-((dBar + 0.45) * (dBar + 0.45)) / 1.15);
            baseAlpha = mix(baseAlpha, min(1.0, baseAlpha + 0.18), seamCover);
        }
        float fa = baseAlpha * fillCov;
        vec4 fillP = vec4(surfRgb * fa, fa);
        outPremul = fillP + outPremul * (1.0 - fillP.a);

        // Crisp live UI content composited strictly inside liquid interior
        if (ubuf.uShadowParams.w > 0.0 && ubuf.uContentAlpha > 0.002) {
            float innerCov = (1.0 - smoothstep(-0.9 - aa, -0.9 + aa, dPx))
                           * smoothstep(-0.2, 1.0, dBar)
                           * frontSide;
            vec4 uiP = texSample * (ubuf.uContentAlpha * innerCov);
            outPremul = uiP + outPremul * (1.0 - uiP.a);
        }

        // Subtle top-edge inner frost highlight in Glass mode
        if (isGlass > 0.5) {
            float innerBand = (1.0 - smoothstep(-2.1, -0.8, dPx)) * smoothstep(-2.4, -1.1, dPx);
            float topBias = clamp(0.65 - (p.y - (ubuf.uBodyRect.y - ubuf.uBodyRect.w)) / max(24.0, ubuf.uBodyRect.w * 1.4), 0.0, 1.0);
            float hlA = 0.22 * innerBand * topBias * smoothstep(0.5, 2.5, dBar) * frontSide;
            vec4 hlP = vec4(vec3(1.0) * hlA, hlA);
            outPremul = hlP + outPremul * (1.0 - hlP.a);
        }
    }

    // Continuous 1.15px anti-aliased rim border along dPx == 0, landing seamlessly onto parent bar's 1px border
    float halfW = 0.58;
    float rimCov = (1.0 - smoothstep(halfW - aa, halfW + aa, abs(dPx + 0.45)))
                 * smoothstep(-0.65, 0.65, dBar)
                 * frontSide;
    if (rimCov > 0.001 && ubuf.uBorderColor.a > 0.002) {
        float ra = ubuf.uBorderColor.a * rimCov;
        vec4 rimP = vec4(ubuf.uBorderColor.rgb * ra, ra);
        outPremul = rimP + outPremul * (1.0 - rimP.a);
    }

    return outPremul * ubuf.qt_Opacity;
}
)";

int main(int argc, char **argv) {
    QCoreApplication app(argc, argv);
    if (argc < 2) {
        qWarning() << "Usage: build_meniscus_qsb <output.frag.qsb>";
        return 1;
    }
    QString outPath = QString::fromLocal8Bit(argv[1]);

    QByteArray frag440 = QByteArray(R"(#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uK;
    float uRecoil;
    float uContentAlpha;
    vec4 uBoxRect;
    vec4 uBodyRect;
    vec4 uBarRect;
    vec4 uSocketRect;
    vec4 uRadii;
    vec4 uExtra;
    vec4 uFillColor;
    vec4 uBorderColor;
    vec4 uShadowColor;
    vec4 uShadowParams;
} ubuf;
layout(binding = 1) uniform sampler2D contentTex;
)") + COMMON_BODY + R"(
void main() {
    fragColor = shadeMeniscus(qt_TexCoord0, texture(contentTex, qt_TexCoord0));
}
)";

    QByteArray frag150 = QByteArray(R"(#version 150
struct buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uK;
    float uRecoil;
    float uContentAlpha;
    vec4 uBoxRect;
    vec4 uBodyRect;
    vec4 uBarRect;
    vec4 uSocketRect;
    vec4 uRadii;
    vec4 uExtra;
    vec4 uFillColor;
    vec4 uBorderColor;
    vec4 uShadowColor;
    vec4 uShadowParams;
};
uniform buf ubuf;
uniform sampler2D contentTex;
in vec2 qt_TexCoord0;
out vec4 fragColor;
)") + COMMON_BODY + R"(
void main() {
    fragColor = shadeMeniscus(qt_TexCoord0, texture(contentTex, qt_TexCoord0));
}
)";

    QByteArray frag120 = QByteArray(R"(#version 120
struct buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uK;
    float uRecoil;
    float uContentAlpha;
    vec4 uBoxRect;
    vec4 uBodyRect;
    vec4 uBarRect;
    vec4 uSocketRect;
    vec4 uRadii;
    vec4 uExtra;
    vec4 uFillColor;
    vec4 uBorderColor;
    vec4 uShadowColor;
    vec4 uShadowParams;
};
uniform buf ubuf;
uniform sampler2D contentTex;
varying vec2 qt_TexCoord0;
)") + COMMON_BODY + R"(
void main() {
    gl_FragData[0] = shadeMeniscus(qt_TexCoord0, texture2D(contentTex, qt_TexCoord0));
}
)";

    QByteArray frag100es = QByteArray(R"(#version 100
precision highp float;
struct buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uK;
    float uRecoil;
    float uContentAlpha;
    vec4 uBoxRect;
    vec4 uBodyRect;
    vec4 uBarRect;
    vec4 uSocketRect;
    vec4 uRadii;
    vec4 uExtra;
    vec4 uFillColor;
    vec4 uBorderColor;
    vec4 uShadowColor;
    vec4 uShadowParams;
};
uniform buf ubuf;
uniform sampler2D contentTex;
varying vec2 qt_TexCoord0;
)") + COMMON_BODY + R"(
void main() {
    gl_FragData[0] = shadeMeniscus(qt_TexCoord0, texture2D(contentTex, qt_TexCoord0));
}
)";

    void *sh = dlopen("/usr/lib64/libshaderc_shared.so.1", RTLD_LAZY);
    if (!sh) { qWarning() << "dlopen libshaderc failed"; return 1; }
    auto init_c = (shaderc_compiler_t(*)())dlsym(sh, "shaderc_compiler_initialize");
    auto rel_c = (void(*)(shaderc_compiler_t))dlsym(sh, "shaderc_compiler_release");
    auto comp = (shaderc_compilation_result_t(*)(shaderc_compiler_t, const char*, size_t, int, const char*, const char*, void*))dlsym(sh, "shaderc_compile_into_spv");
    auto status_fn = (int(*)(shaderc_compilation_result_t))dlsym(sh, "shaderc_result_get_compilation_status");
    auto err_fn = (const char*(*)(shaderc_compilation_result_t))dlsym(sh, "shaderc_result_get_error_message");
    auto len_fn = (size_t(*)(shaderc_compilation_result_t))dlsym(sh, "shaderc_result_get_length");
    auto bytes_fn = (const char*(*)(shaderc_compilation_result_t))dlsym(sh, "shaderc_result_get_bytes");
    auto rel_r = (void(*)(shaderc_compilation_result_t))dlsym(sh, "shaderc_result_release");

    shaderc_compiler_t c = init_c();
    shaderc_compilation_result_t r = comp(c, frag440.constData(), (size_t)frag440.size(), 1, "meniscus_gooey.frag", "main", nullptr);
    if (status_fn(r) != 0) {
        qWarning() << "SPIR-V compile failed:" << err_fn(r);
        return 1;
    }
    QByteArray spv(bytes_fn(r), (int)len_fn(r));
    rel_r(r);
    rel_c(c);

    QShaderDescription desc;
    auto *dp = QShaderDescriptionPrivate::get(&desc);

    QShaderDescription::InOutVariable in0;
    in0.name = "qt_TexCoord0";
    in0.type = QShaderDescription::Vec2;
    in0.location = 0;
    dp->inVars.append(in0);

    QShaderDescription::InOutVariable out0;
    out0.name = "fragColor";
    out0.type = QShaderDescription::Vec4;
    out0.location = 0;
    dp->outVars.append(out0);

    QShaderDescription::InOutVariable samp0;
    samp0.name = "contentTex";
    samp0.type = QShaderDescription::Sampler2D;
    samp0.binding = 1;
    samp0.descriptorSet = 0;
    dp->combinedImageSamplers.append(samp0);

    QShaderDescription::UniformBlock ub;
    ub.blockName = "buf";
    ub.structName = "ubuf";
    ub.binding = 0;
    ub.descriptorSet = 0;
    ub.size = 240;
    ub.members.append({"qt_Matrix",     QShaderDescription::Mat4,  0,   64, {}, 0, 16, false, {}});
    ub.members.append({"qt_Opacity",    QShaderDescription::Float, 64,  4,  {}, 0, 0,  false, {}});
    ub.members.append({"uK",            QShaderDescription::Float, 68,  4,  {}, 0, 0,  false, {}});
    ub.members.append({"uRecoil",       QShaderDescription::Float, 72,  4,  {}, 0, 0,  false, {}});
    ub.members.append({"uContentAlpha", QShaderDescription::Float, 76,  4,  {}, 0, 0,  false, {}});
    ub.members.append({"uBoxRect",      QShaderDescription::Vec4,  80,  16, {}, 0, 0,  false, {}});
    ub.members.append({"uBodyRect",     QShaderDescription::Vec4,  96,  16, {}, 0, 0,  false, {}});
    ub.members.append({"uBarRect",      QShaderDescription::Vec4,  112, 16, {}, 0, 0,  false, {}});
    ub.members.append({"uSocketRect",   QShaderDescription::Vec4,  128, 16, {}, 0, 0,  false, {}});
    ub.members.append({"uRadii",        QShaderDescription::Vec4,  144, 16, {}, 0, 0,  false, {}});
    ub.members.append({"uExtra",        QShaderDescription::Vec4,  160, 16, {}, 0, 0,  false, {}});
    ub.members.append({"uFillColor",    QShaderDescription::Vec4,  176, 16, {}, 0, 0,  false, {}});
    ub.members.append({"uBorderColor",  QShaderDescription::Vec4,  192, 16, {}, 0, 0,  false, {}});
    ub.members.append({"uShadowColor",  QShaderDescription::Vec4,  208, 16, {}, 0, 0,  false, {}});
    ub.members.append({"uShadowParams", QShaderDescription::Vec4,  224, 16, {}, 0, 0,  false, {}});
    dp->uniformBlocks.append(ub);

    QShader shader;
    shader.setStage(QShader::FragmentStage);
    shader.setDescription(desc);
    shader.setShader(QShaderKey(QShader::SpirvShader, QShaderVersion(100)), QShaderCode(spv, "main"));
    shader.setShader(QShaderKey(QShader::GlslShader, QShaderVersion(100, QShaderVersion::GlslEs)), QShaderCode(frag100es, "main"));
    shader.setShader(QShaderKey(QShader::GlslShader, QShaderVersion(120)), QShaderCode(frag120, "main"));
    shader.setShader(QShaderKey(QShader::GlslShader, QShaderVersion(150)), QShaderCode(frag150, "main"));

    QDir().mkpath(QFileInfo(outPath).absolutePath());
    QFile out(outPath);
    if (!out.open(QIODevice::WriteOnly)) {
        qWarning() << "Failed to open output:" << outPath;
        return 1;
    }
    out.write(shader.serialized());
    out.close();
    qDebug() << "Built meniscus v3 fluid pinch-off shader:" << outPath << "size:" << out.size() << "spv:" << spv.size();
    return 0;
}
