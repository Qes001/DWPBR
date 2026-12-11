// ============================================================================
// DWPBR · 宝石
//
// 比玻璃多三件事：
//   1. 色散：R/G/B 用三个略不同的 IOR 各折射一次再拼回去（钻石的彩色边缘）；
//   2. 内部反射：折射方向上再补一层环境色，模拟内部刻面互相反射；
//   3. 吸收带色：厚处饱和，薄处通透（ruby / emerald / sapphire 都靠这条）。
// ============================================================================
#ifndef DWPBR_GEM_BODY_INCLUDED
#define DWPBR_GEM_BODY_INCLUDED

#include "DWPBRCommon.cginc"

sampler2D _DWPBRBackground;
float4 _DWPBRBackground_TexelSize;

half _RefractStrength;
half _IOR;
half _Dispersion;
half _Thickness;
half _AbsorptionDensity;
half _Sparkle;
half4 _ReflectionTint;
half4 _InnerColor;

half2 dwGemRefractUV(dwV2F i, half3 N, half3 V, half ior, half thickness)
{
    half3 R = refract(-V, N, 1.0 / max(ior, 1.001));
    return dwScreenUV(i) + R.xy * (_RefractStrength * thickness * 0.12);
}

half4 dwFragGem(dwV2F i) : SV_Target
{
    half4 tex = tex2D(_MainTex, i.uv.xy);
    half3 N = dwNormal(i);
    half3 V = normalize(_WorldSpaceCameraPos - i.wP);

    half NdotV = saturate(abs(dot(N, V)));
    half fres  = pow(saturate(1.0 - NdotV), 5.0);
    half F     = saturate(_Reflectivity + (1.0 - _Reflectivity) * fres);

    half thickness = max(_Thickness, 0.001) * (1.0 + 0.9 * (1.0 - NdotV));
    half thR = thickness * 1.0;
    half thG = thickness * 0.92;
    half thB = thickness * 0.85;

    // 三通道色散折射
    half disp = max(_Dispersion, 0.0);
    half3 refr;
    refr.r = tex2D(_DWPBRBackground, dwGemRefractUV(i, N, V, _IOR * (1.0 - disp), thR)).r;
    refr.g = tex2D(_DWPBRBackground, dwGemRefractUV(i, N, V, _IOR, thG)).g;
    refr.b = tex2D(_DWPBRBackground, dwGemRefractUV(i, N, V, _IOR * (1.0 + disp), thB)).b;

    // 吸收带色
    half3 absorb = exp(-max(_AbsorptionDensity, 0.0) * thickness * (half3(1.0, 1.0, 1.0) - _AbsorptionColor.rgb));
    refr *= absorb * _Color.rgb * tex.rgb;

    // 内部刻面反射 + 环境
    half3 Rdir = reflect(-V, N);
    half3 env  = dwSH(Rdir) + dwFakeEnv(Rdir);
    if (_EnvWeight > 0.001)
        env = lerp(env, texCUBElod(_EnvCube, float4(Rdir, saturate(1.0 - _Smoothness) * 7.0)).rgb * _EnvIntensity, saturate(_EnvWeight));
    env += dwMatcap(N, V);          // ME 面板里能挂的假反射
    env *= _ReflectionTint.rgb;

    // 内部刻面：法线取反再来一次折射 = 内部全反射的假象，颜色取背景 → 宝石"有内容"
    half2 uvInner = dwGemRefractUV(i, -N, V, _IOR, thickness);
    half3 inner = tex2D(_DWPBRBackground, uvInner).rgb * absorb * _InnerColor.rgb * _Sparkle;

    dwSurface s;
    s.albedo = half3(0.0, 0.0, 0.0);
    s.N      = N;
    s.V      = V;
    s.rough  = max(1.0 - _Smoothness, 0.02);
    s.metal  = 0.0;
    s.F0     = half3(_Reflectivity, _Reflectivity, _Reflectivity) * _SpecTint.rgb;
    s.occ    = 1.0;

    half3 L     = normalize(UnityWorldSpaceLightDir(i.wP));
    half  atten = dwShadow(i);
    half3 spec  = dwDirect(s, L, _LightColor0.rgb, atten) * 1.5;

    // 内部反射不按外部菲涅尔衰减：宝石"亮"就亮在这里
    half3 col = refr * (1.0 - F) + env * F + inner * 0.6 + spec;
    col = lerp(tex2D(_DWPBRBackground, dwScreenUV(i)).rgb, col, saturate(_Alpha * tex.a));

    return half4(col, 1.0);
}

#endif // DWPBR_GEM_BODY_INCLUDED
