// ============================================================================
// DWPBR · 玻璃
//
// 做法：GrabPass 抓一张背景 → 按折射方向在屏幕空间偏移取样 →
//       乘 Beer-Lambert 吸收（厚度越大越暗越浓）→ 混上菲涅尔反射与直接高光。
// 双面渲染时用 |N·V| 做菲涅尔，背面不会突然变成死黑。
// 因为自己把背景合成进来了，所以最终颜色直接覆盖（Blend Off）。
// ============================================================================
#ifndef DWPBR_GLASS_BODY_INCLUDED
#define DWPBR_GLASS_BODY_INCLUDED

#include "DWPBRCommon.cginc"

sampler2D _DWPBRBackground;
float4 _DWPBRBackground_TexelSize;

half _RefractStrength;
half _IOR;
half _Thickness;
half _AbsorptionDensity;
half _Fuzz;
half4 _ReflectionTint;

half4 dwFragGlass(dwV2F i) : SV_Target
{
    half4 tex = tex2D(_MainTex, i.uv.xy);
    half3 N = dwNormal(i);
    half3 V = normalize(_WorldSpaceCameraPos - i.wP);

    half NdotV = saturate(abs(dot(N, V)));   // 双面：背面也能算出像样的菲涅尔
    half2 suv  = dwScreenUV(i);

    // 菲涅尔
    half fres = pow(saturate(1.0 - NdotV), 5.0);
    half F    = saturate(_Reflectivity + (1.0 - _Reflectivity) * fres);

    // 厚度：正对着看最薄（穿过一层），掠射时穿得更长
    half thickness = max(_Thickness, 0.001) * (1.0 + 0.8 * (1.0 - NdotV));

    // 折射：折射方向在屏幕上的偏移，真实感全靠它
    half3 Rdir = refract(-V, N, 1.0 / max(_IOR, 1.001));
    half2 offset = Rdir.xy * (_RefractStrength * thickness * 0.12);

    // 磨砂玻璃：十字四次采样
    half2 fz = _DWPBRBackground_TexelSize.xy * max(_Fuzz, 0.0) * 6.0;
    half3 bg = 0.0;
    bg += tex2D(_DWPBRBackground, suv + offset + float2( fz.x, 0.0)).rgb * 0.25;
    bg += tex2D(_DWPBRBackground, suv + offset + float2(-fz.x, 0.0)).rgb * 0.25;
    bg += tex2D(_DWPBRBackground, suv + offset + float2(0.0,  fz.y)).rgb * 0.25;
    bg += tex2D(_DWPBRBackground, suv + offset + float2(0.0, -fz.y)).rgb * 0.25;

    // 吸收：Beer-Lambert
    half3 absorb = exp(-max(_AbsorptionDensity, 0.0) * thickness * (half3(1.0, 1.0, 1.0) - _AbsorptionColor.rgb));
    half3 refr = bg * absorb * _Color.rgb * tex.rgb;

    // 环境反射（Cube 优先，没有就用 SH）
    half3 Renv = reflect(-V, N);
    half3 env  = dwSH(Renv) + dwFakeEnv(Renv);
    if (_EnvWeight > 0.001)
        env = lerp(env, texCUBElod(_EnvCube, float4(Renv, saturate(1.0 - _Smoothness) * 7.0)).rgb * _EnvIntensity, saturate(_EnvWeight));
    env += dwMatcap(N, V);          // ME 面板里能挂的假反射
    env *= _ReflectionTint.rgb;

    // 直接高光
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
    half3 spec  = dwDirect(s, L, _LightColor0.rgb, atten);

    half3 col = refr * (1.0 - F) + env * F + spec;
    col = lerp(bg, col, saturate(_Alpha * tex.a));

    return half4(col, 1.0);
}

#endif // DWPBR_GLASS_BODY_INCLUDED
