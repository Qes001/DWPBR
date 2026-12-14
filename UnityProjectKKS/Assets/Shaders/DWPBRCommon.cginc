// ============================================================================
// DWPBR · 通用 PBR 库（Koikatsu / Koikatsu Sunshine）
//
// 目标引擎：Unity 5.6.2f1（KK）与 Unity 2019.4.9f1（KKS），内置前向渲染管线。
//
// 这里放的是「所有材质类型共用」的东西：
//   * 结构体 / 顶点函数（带 TBN、屏幕坐标、阴影坐标）
//   * BRDF：GGX、Smith 高度相关可见性、Schlick 菲涅尔、各向异性 GGX
//   * 间接光：场景 SH（KK 里就是环境光）+ 可选 Cube 环境反射 + MatCap
//   * 描边（反向外扩）与法线贴图展开
//
// 参数命名统一，具体某个着色器在 Properties 里只暴露它需要的那些。
// ============================================================================
#ifndef DWPBR_COMMON_INCLUDED
#define DWPBR_COMMON_INCLUDED

#include "UnityCG.cginc"
#include "UnityLightingCommon.cginc"
#include "AutoLight.cginc"

#define DWPBR_PI     3.14159265359
#define DWPBR_INV_PI 0.31830988618
#define DWPBR_EPS    1e-5

// ---------------------------------------------------------------- 贴图
// 注意：d3d9 的 ps_3_0 只有 16 个 sampler 槽位，所以这里只声明「公共函数真的会采样」的那几个；
// _AlphaMask / _MetallicGlossMap / _EmissionMap 由各材质类型的 *Body.cginc 自己声明，
// 皮肤（贴图槽最多的一个）则用 DWPBR_NO_BUMPMAP 跳过 _BumpMap，把槽位全留给 KK 的原版皮肤贴图。
sampler2D _MainTex;          float4 _MainTex_ST;
sampler2D _OcclusionMap;
sampler2D _MatCap;
samplerCUBE _EnvCube;

#ifndef DWPBR_NO_BUMPMAP
sampler2D _BumpMap;
#endif

// ---------------------------------------------------------------- 标量 / 颜色
half4 _Color;
half4 _SpecTint;
half4 _SheenColor;
half4 _AmbientColor;
half4 _EmissionColor;
half4 _RimColor;
half4 _LineColor;
half4 _AbsorptionColor;
half4 _EnvSkyColor;
half4 _EnvGroundColor;

half _BumpScale;
half _Alpha;
half _Cutoff;
half _UseCutoff;
half _UseAlphaMask;
half _Smoothness;
half _Metallic;
half _UseMetallicMap;
half _Reflectivity;
half _SpecIntensity;
half _DiffuseIntensity;
half _SpecBoost;
half _SheenStrength;
half _SheenPower;
half _AmbientBoost;
half _Brightness;
half _ShadowStrength;
half _UseOcclusionMap;
half _EmissionStrength;
half _EnvWeight;
half _EnvIntensity;
half _MatCapStrength;
half _RimPower;
half _RimStrength;
half _LineWidth;
half _CullMode;
half _ZWriteMode;
half _EnvSkyStrength;

// ============================================================================
// 顶点 / 插值结构
// ============================================================================
struct dwAppdata
{
    float4 vertex   : POSITION;
    float3 normal   : NORMAL;
    float4 tangent  : TANGENT;
    float2 texcoord : TEXCOORD0;
    half4  color    : COLOR;
};

struct dwV2F
{
    float4 pos       : SV_POSITION;
    float4 uv        : TEXCOORD0;   // xy = 走 Tiling/Offset 的 uv，zw = 原始 uv
    float3 wN        : TEXCOORD1;
    float3 wT        : TEXCOORD2;
    float3 wB        : TEXCOORD3;
    float3 wP        : TEXCOORD4;
    float4 screenPos : TEXCOORD5;
    UNITY_SHADOW_COORDS(6)
};

// 描边用的最简结构
struct dwOutlineV2F
{
    float4 pos : SV_POSITION;
};

dwV2F dwVert(dwAppdata v)
{
    dwV2F o;
    UNITY_INITIALIZE_OUTPUT(dwV2F, o);

    o.pos = UnityObjectToClipPos(v.vertex);
    o.uv  = float4(TRANSFORM_TEX(v.texcoord, _MainTex), v.texcoord);

    o.wN = UnityObjectToWorldNormal(v.normal);
    o.wT = UnityObjectToWorldDir(v.tangent.xyz);
    // 法线贴图的副切线：跟着镜像缩放翻符号
    o.wB = cross(o.wN, o.wT) * (v.tangent.w * unity_WorldTransformParams.w);

    o.wP        = mul(unity_ObjectToWorld, v.vertex).xyz;
    o.screenPos = ComputeScreenPos(o.pos);

    TRANSFER_SHADOW(o);
    return o;
}

// ============================================================================
// 采样辅助
// ============================================================================

half3 dwAlbedo(dwV2F i, half4 tint)
{
    return tex2D(_MainTex, i.uv.xy).rgb * tint.rgb;
}

// 切线空间法线 → 世界空间法线
#ifndef DWPBR_NO_BUMPMAP
half3 dwNormal(dwV2F i)
{
    half3 n = UnpackNormal(tex2D(_BumpMap, i.uv.zw));
    n.xy *= _BumpScale;
    n.z = max(n.z, 0.08);
    n = normalize(n);
    return normalize(i.wT * n.x + i.wB * n.y + i.wN * n.z);
}
#endif

// 贴图里的 AO（没用遮罩时返回 1）
half dwOcclusion(dwV2F i)
{
    half ao = tex2D(_OcclusionMap, i.uv.zw).r;
    return lerp(1.0, ao, saturate(_UseOcclusionMap));
}

// 屏幕 uv（GrabPass / 折射用）
float2 dwScreenUV(dwV2F i)
{
    return i.screenPos.xy / max(i.screenPos.w, DWPBR_EPS);
}

// UNITY_LIGHT_ATTENUATION 只在前向光的 multi_compile 里才有定义，
// 描边 / 投影这类没有光照关键字的 Pass 会走到 else 分支
#if defined(POINT) || defined(SPOT) || defined(DIRECTIONAL) || defined(POINT_COOKIE) || defined(DIRECTIONAL_COOKIE)
half dwShadow(dwV2F i)
{
    UNITY_LIGHT_ATTENUATION(atten, i, i.wP);
    return lerp(1.0, atten, saturate(_ShadowStrength));
}
#else
half dwShadow(dwV2F i)
{
    return 1.0;
}
#endif

// ============================================================================
// BRDF
// ============================================================================

// GGX 法线分布
half dwD_GGX(half NdotH, half rough)
{
    half a2  = max(rough * rough, 1e-6);
    half d   = NdotH * NdotH * (a2 - 1.0) + 1.0;
    return a2 / max(DWPBR_PI * d * d, DWPBR_EPS);
}

// Smith 高度相关可见性项（已经是 1/(4·NdotL·NdotV) 的形式）
half dwV_SmithJoint(half NdotV, half NdotL, half rough)
{
    half a2 = rough * rough;
    half lv = NdotL * sqrt(NdotV * NdotV * (1.0 - a2) + a2);
    half ll = NdotV * sqrt(NdotL * NdotL * (1.0 - a2) + a2);
    return 0.5 / max(lv + ll, DWPBR_EPS);
}

half3 dwF_Schlick(half3 F0, half VdotH)
{
    return F0 + (1.0 - F0) * pow(saturate(1.0 - VdotH), 5.0);
}

// 各向异性 GGX 法线分布：at = 切线方向粗糙度，ab = 副切线方向粗糙度
half dwD_GGXAniso(half NdotH, half TdotH, half BdotH, half at, half ab)
{
    half a2 = max(at * ab, 1e-6);
    half3 v = half3(ab * TdotH, at * BdotH, a2 * NdotH);
    half  v2 = max(dot(v, v), 1e-6);
    half  w2 = a2 / v2;
    return saturate(a2 * w2 * w2 * DWPBR_INV_PI);
}

// ============================================================================
// 间接光
// ============================================================================

half3 dwSH(half3 dir)
{
    return max(ShadeSH9(half4(dir, 1.0)), half3(0.0, 0.0, 0.0));
}

half3 dwAmbientDiffuse(half3 albedo, half3 N, half metal, half occ)
{
    half3 sh  = dwSH(N);
    half3 amb = _AmbientColor.rgb + sh * _AmbientBoost;
    return amb * albedo * (1.0 - metal) * occ;
}

// 假天空：KK 里没有反射探针，靠「上亮下暗」的渐变给金属/玻璃一点方向感
half3 dwFakeEnv(half3 dir)
{
    if (_EnvSkyStrength <= 0.001) return half3(0.0, 0.0, 0.0);
    half t = saturate(dir.y * 0.5 + 0.5);
    return lerp(_EnvGroundColor.rgb, _EnvSkyColor.rgb, t) * _EnvSkyStrength;
}

// 环境镜面：SH + 假天空打底，可选 Cube 环境（Cube 需要额外工具挂）
half3 dwEnvSpecular(half3 N, half3 V, half3 F0, half rough, half occ)
{
    half3 R  = reflect(-V, N);
    half3 sh = dwSH(R) + dwFakeEnv(R);

    half3 env = sh;
    if (_EnvWeight > 0.001)
    {
        // 粗糙度 → mip，越粗糙越糊
        half3 cube = texCUBElod(_EnvCube, float4(R, saturate(rough) * 7.0)).rgb;
        env = lerp(sh, cube * _EnvIntensity, saturate(_EnvWeight));
    }

    // 环境菲涅尔（粗糙面用 1-rough 把掠射反射压回去）
    half  oneMinusR = saturate(1.0 - rough);
    half3 fr = pow(saturate(1.0 - saturate(dot(N, V))), 5.0);
    half3 F  = F0 + (max(half3(oneMinusR, oneMinusR, oneMinusR), F0) - F0) * fr;

    return env * F * _SpecBoost * occ;
}

// MatCap：视角空间的球面映射，KK 里常用作假反射
half3 dwMatcap(half3 N, half3 V)
{
    if (_MatCapStrength <= 0.001) return half3(0.0, 0.0, 0.0);
    half3 nv = mul((float3x3)UNITY_MATRIX_V, N);
    float2 muv = nv.xy * 0.5 + 0.5;
    return tex2D(_MatCap, muv).rgb * _MatCapStrength;
}

// 边缘光（菲涅尔幂次）
half3 dwRim(half3 N, half3 V)
{
    if (_RimStrength <= 0.001) return half3(0.0, 0.0, 0.0);
    half fres = pow(saturate(1.0 - saturate(dot(N, V))), max(_RimPower, 0.5));
    return _RimColor.rgb * fres * _RimStrength;
}

// 布料 / 丝袜的掠射丝光（retro-reflective 近似）
half3 dwSheen(half3 N, half3 V, half3 L, half atten, half3 lightColor)
{
    if (_SheenStrength <= 0.001) return half3(0.0, 0.0, 0.0);
    half  NdotV = saturate(dot(N, V));
    half  NdotL = saturate(dot(N, L));
    half  rim   = pow(saturate(1.0 - NdotV), max(_SheenPower, 0.5));
    half3 col   = _SheenColor.rgb * rim * (0.35 + 0.65 * NdotL) * _SheenStrength;
    return col * (lightColor * atten * 0.5 + dwSH(N) * 0.5);
}

// ============================================================================
// 直接光
// ============================================================================
struct dwSurface
{
    half3 albedo;
    half3 N;
    half3 V;
    half  rough;
    half  metal;
    half3 F0;
    half  occ;
};

half3 dwDirect(dwSurface s, half3 L, half3 lightColor, half atten)
{
    half NdotL = saturate(dot(s.N, L));
    half NdotV = saturate(dot(s.N, s.V));
    half3 H    = normalize(L + s.V);
    half NdotH = saturate(dot(s.N, H));
    half VdotH = saturate(dot(s.V, H));

    half  D    = dwD_GGX(NdotH, s.rough);
    half  Vis  = dwV_SmithJoint(NdotV, NdotL, s.rough);
    half3 F    = dwF_Schlick(s.F0, VdotH);

    half3 spec = D * Vis * F * NdotL * _SpecIntensity * _SpecBoost;
    // Unity 的 _LightColor0 已含 π 因子，所以漫反射不再除 π，和内置 Standard 保持同一亮度基准
    half3 diff = s.albedo * (1.0 - s.metal) * NdotL * _DiffuseIntensity;

    return (diff + spec) * lightColor * atten;
}

// 各向异性直接光（头发 / 拉丝金属）
half3 dwDirectAniso(dwSurface s, half3 T, half3 L, half3 lightColor, half atten, half aniso)
{
    half NdotL = saturate(dot(s.N, L));
    half NdotV = saturate(dot(s.N, s.V));
    half3 B = normalize(cross(s.N, T));
    half3 H = normalize(L + s.V);

    half TdotH = dot(T, H);
    half BdotH = dot(B, H);
    half NdotH = saturate(dot(s.N, H));
    half VdotH = saturate(dot(s.V, H));

    half at = clamp(s.rough * (1.0 + aniso), 0.002, 1.0);
    half ab = clamp(s.rough * (1.0 - aniso), 0.002, 1.0);

    half  D   = dwD_GGXAniso(NdotH, TdotH, BdotH, at, ab);
    half  Vis = dwV_SmithJoint(NdotV, NdotL, sqrt(at * ab));
    half3 F   = dwF_Schlick(s.F0, VdotH);

    half3 spec = D * Vis * F * NdotL * _SpecIntensity * _SpecBoost;
    half3 diff = s.albedo * (1.0 - s.metal) * NdotL * _DiffuseIntensity;

    return (diff + spec) * lightColor * atten;
}

// ============================================================================
// 描边（反向外扩，KK 惯例：世界空间偏移）
// ============================================================================
dwOutlineV2F dwVertOutline(dwAppdata v)
{
    dwOutlineV2F o;
    float3 wN   = UnityObjectToWorldNormal(v.normal);
    float4 wpos = mul(unity_ObjectToWorld, v.vertex);
    wpos.xyz   += normalize(wN) * _LineWidth;
    o.pos = mul(UNITY_MATRIX_VP, float4(wpos.xyz, 1.0));
    return o;
}

half4 dwFragOutline(dwOutlineV2F i) : SV_Target
{
    if (_LineWidth < 0.00001) discard;
    return _LineColor;
}

#endif // DWPBR_COMMON_INCLUDED
