// ============================================================================
// DWPBR · 投影通道（ShadowCaster）
//
// 单独一份、只依赖 UnityCG：投影 Pass 里 Unity 会定义 SHADOWS_DEPTH 但没有 SPOT，
// 此时 AutoLight.cginc 里的 TRANSFER_SHADOW 是没有定义的，把整套光照库 include
// 进去会直接编译报错。投影只需要 alpha 裁剪，所以这里不碰光照。
// ============================================================================
#ifndef DWPBR_SHADOWCASTER_INCLUDED
#define DWPBR_SHADOWCASTER_INCLUDED

#include "UnityCG.cginc"

sampler2D _MainTex;
float4 _MainTex_ST;
sampler2D _AlphaMask;
half4 _Color;
half _Alpha;
half _Cutoff;
half _UseCutoff;
half _UseAlphaMask;

struct dwShadowCasterV2F
{
    V2F_SHADOW_CASTER;
    float2 uv : TEXCOORD1;
};

dwShadowCasterV2F dwVertShadowCaster(appdata_base v)
{
    dwShadowCasterV2F o;
    o.uv = TRANSFORM_TEX(v.texcoord, _MainTex);
    TRANSFER_SHADOW_CASTER_NORMALOFFSET(o)
    return o;
}

float4 dwFragShadowCaster(dwShadowCasterV2F i) : SV_Target
{
    half maskA = lerp(1.0, tex2D(_AlphaMask, i.uv).r, saturate(_UseAlphaMask));
    half a = tex2D(_MainTex, i.uv).a * _Color.a * _Alpha * maskA;
    if (_UseCutoff > 0.5) clip(a - _Cutoff);
    SHADOW_CASTER_FRAGMENT(i)
}

#endif // DWPBR_SHADOWCASTER_INCLUDED
