// ============================================================================
// DWPBRHair · 头发
// 各向异性 GGX + 双层高光 + 根梢渐变 + 可选 Alpha 裁剪，默认双面渲染
// ============================================================================
Shader "DWPBRHair"
{
    Properties
    {
        _MainTex ("发丝贴图 RGB / A", 2D) = "white" {}
        _Color ("染色", Color) = (1,1,1,1)
        _BumpMap ("法线贴图", 2D) = "bump" {}
        _BumpScale ("法线强度", Range(0,3)) = 1

        _Alpha ("不透明度", Range(0,1)) = 1
        _UseCutoff ("Alpha 裁剪", Range(0,1)) = 0
        _Cutoff ("裁剪阈值", Range(0,1)) = 0.35

        _Smoothness ("光滑度", Range(0,1)) = 0.5
        _SpecTint ("高光染色", Color) = (0.85,0.87,0.95,1)
        _Reflectivity ("基础反射率 F0", Range(0,0.2)) = 0.05
        _SpecIntensity ("高光强度", Range(0,3)) = 1
        _DiffuseIntensity ("漫反射强度", Range(0,2)) = 1
        _SpecBoost ("高光增益", Range(0,4)) = 1
        _SpecReduce ("降低反光", Range(0,1)) = 0

        _Aniso ("各向异性强度", Range(0,1)) = 0.85
        _HairShift ("主高光切线偏移", Range(-1,1)) = 0.06
        _SecondSpec ("次高光强度", Range(0,2)) = 0.45
        _SecondShift ("次高光切线偏移", Range(-1,1)) = -0.16

        _GradientColor ("发根颜色（乘）", Color) = (0.62,0.6,0.66,1)
        _GradientPower ("根梢渐变曲线", Range(0,6)) = 0
        _GradientFlip ("渐变方向反转", Range(0,1)) = 0

        _SheenColor ("边缘丝光颜色", Color) = (0.6,0.6,0.68,1)
        _SheenStrength ("边缘丝光强度", Range(0,2)) = 0.25
        _SheenPower ("边缘丝光锐度", Range(0.5,8)) = 3.5

        _EmissionMap ("自发光图", 2D) = "white" {}
        _EmissionColor ("自发光颜色", Color) = (0,0,0,1)
        _EmissionStrength ("自发光强度", Range(0,8)) = 0

        _EnvCube ("环境反射 Cube", Cube) = "" {}
        _EnvSkyColor ("假天空：上方颜色", Color) = (0.45,0.5,0.62,1)
        _EnvGroundColor ("假天空：下方颜色", Color) = (0.1,0.1,0.12,1)
        _EnvSkyStrength ("假天空强度", Range(0,3)) = 0.3
        _EnvWeight ("环境 Cube 权重", Range(0,1)) = 0
        _EnvIntensity ("环境反射强度", Range(0,4)) = 1

        _RimColor ("边缘光颜色", Color) = (0.65,0.72,1,1)
        _RimPower ("边缘光锐度", Range(0.5,8)) = 4
        _RimStrength ("边缘光强度", Range(0,2)) = 0

        _AmbientColor ("环境光底色", Color) = (0.07,0.075,0.1,1)
        _AmbientBoost ("场景 SH 强度", Range(0,3)) = 0.5
        _Brightness ("暗部提亮", Range(0,2)) = 0
        _ShadowStrength ("阴影强度", Range(0,1)) = 0
        _LightReduce ("降低光线影响", Range(0,1)) = 0

        _LineColor ("描边颜色", Color) = (0.02,0.02,0.03,1)
        _LineWidth ("描边宽度", Range(0,0.05)) = 0
        _CullMode ("剔除 (0关/1正/2背)", Range(0,2)) = 0
        _ZWriteMode ("写深度", Range(0,1)) = 1
    }

    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        LOD 300

        Pass
        {
            Name "OUTLINE"
            Tags { "LightMode"="Always" }
            Cull Front
            ZWrite On
            ZTest LEqual
            Blend SrcAlpha OneMinusSrcAlpha

            CGPROGRAM
            #pragma vertex dwVertOutline
            #pragma fragment dwFragOutline
            #pragma target 3.0
            #include "DWPBRCommon.cginc"
            ENDCG
        }

        Pass
        {
            Name "FORWARD"
            Tags { "LightMode"="ForwardBase" }
            Cull [_CullMode]
            ZWrite [_ZWriteMode]
            ZTest LEqual
            Offset -1, -1
            Blend SrcAlpha OneMinusSrcAlpha

            CGPROGRAM
            #pragma vertex dwVert
            #pragma fragment dwFragHair
            #pragma target 3.0
            #pragma multi_compile_fwdbase
            #include "DWPBRHairBody.cginc"
            ENDCG
        }

        Pass
        {
            Name "FORWARD_ADD"
            Tags { "LightMode"="ForwardAdd" }
            Cull [_CullMode]
            ZWrite Off
            ZTest LEqual
            Offset -1, -1
            Blend SrcAlpha One

            CGPROGRAM
            #pragma vertex dwVert
            #pragma fragment dwFragHairAdd
            #pragma target 3.0
            #pragma multi_compile_fwdadd_fullshadows
            #include "DWPBRHairBody.cginc"
            ENDCG
        }

        Pass
        {
            Name "ShadowCaster"
            Tags { "LightMode"="ShadowCaster" }
            Cull Off
            ZWrite On
            ZTest LEqual
            Offset 1, 1

            CGPROGRAM
            #pragma vertex dwVertShadowCaster
            #pragma fragment dwFragShadowCaster
            #pragma target 3.0
            #pragma multi_compile_shadowcaster
            #include "DWPBRShadowCaster.cginc"
            ENDCG
        }
    }
    Fallback Off
}
